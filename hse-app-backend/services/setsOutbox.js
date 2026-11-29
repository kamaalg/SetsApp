const { randomUUID } = require('crypto');
const pool = require('../config/database');
const config = require('../config/sets');
const client = require('./setsClient');
const { buildSubmissionPayload } = require('./submissionMapper');

// Load everything the mapper needs for one audit.
async function loadAuditContext(auditId) {
  const auditRes = await pool.query('SELECT * FROM audit_reports WHERE id = $1', [auditId]);
  if (auditRes.rows.length === 0) return null;
  const audit = auditRes.rows[0];

  const checklistRes = await pool.query('SELECT * FROM checklists WHERE id = $1', [
    audit.checklist_id,
  ]);
  const checklist = checklistRes.rows[0] || {};

  const itemsRes = await pool.query(
    'SELECT * FROM checklist_items WHERE checklist_id = $1 ORDER BY order_index',
    [audit.checklist_id]
  );
  const responsesRes = await pool.query(
    'SELECT * FROM audit_responses WHERE audit_id = $1',
    [auditId]
  );

  return { audit, checklist, items: itemsRes.rows, responses: responsesRes.rows };
}

async function upsertOutbox(auditId, idempotencyKey, payload, status) {
  const res = await pool.query(
    `INSERT INTO sets_submission_outbox (audit_id, idempotency_key, payload, status)
     VALUES ($1, $2, $3::jsonb, $4)
     ON CONFLICT (audit_id) DO UPDATE
       SET payload = EXCLUDED.payload, updated_at = NOW()
     RETURNING *`,
    [auditId, idempotencyKey, JSON.stringify(payload), status]
  );
  return res.rows[0];
}

async function markResult(id, attemptInc, fields) {
  await pool.query(
    `UPDATE sets_submission_outbox
       SET status = $2,
           attempts = attempts + $3,
           http_status = $4,
           last_error = $5,
           response = $6::jsonb,
           updated_at = NOW()
     WHERE id = $1`,
    [
      id,
      fields.status,
      attemptInc,
      fields.http_status ?? null,
      fields.last_error ?? null,
      fields.response ? JSON.stringify(fields.response) : null,
    ]
  );
}

// Attempt one delivery for an outbox row that already has a payload.
async function deliver(row) {
  const requestId = randomUUID();
  const result = await client.submitChecklist(row.payload, {
    idempotencyKey: row.idempotency_key,
    requestId,
  });

  if (result.ok) {
    await markResult(row.id, 1, {
      status: result.duplicate ? 'duplicate' : 'sent',
      http_status: result.status,
      response: { ...(result.body || {}), simulated: result.simulated || false, requestId },
    });
  } else {
    await markResult(row.id, 1, {
      status: 'failed',
      http_status: result.status,
      last_error: result.error,
      response: result.body || null,
    });
  }
  return result;
}

/**
 * Build the payload for a completed audit, persist it to the outbox, and try
 * to deliver it once. Never throws — delivery failures are recorded for retry.
 * Returns a small summary suitable for the API response.
 */
async function enqueueAndSend(auditId) {
  try {
    const ctx = await loadAuditContext(auditId);
    if (!ctx) return { queued: false, error: 'audit not found' };

    const { payload, idempotencyKey } = buildSubmissionPayload(ctx);

    if (!config.enabled) {
      await upsertOutbox(auditId, idempotencyKey, payload, 'skipped');
      return { queued: true, sent: false, status: 'skipped', reason: 'SETS_ENABLED=false' };
    }

    const row = await upsertOutbox(auditId, idempotencyKey, payload, 'pending');
    const result = await deliver(row);
    return {
      queued: true,
      sent: result.ok,
      duplicate: result.duplicate || false,
      simulated: result.simulated || false,
      status: result.ok ? (result.duplicate ? 'duplicate' : 'sent') : 'failed',
      error: result.ok ? undefined : result.error,
    };
  } catch (err) {
    console.error('[SETS] enqueueAndSend error:', err.message);
    return { queued: false, error: err.message };
  }
}

/**
 * Retry pending/failed deliveries that haven't exhausted maxRetries.
 * Called on an interval from server.js when SETS is enabled.
 */
async function retryPending() {
  if (!config.enabled || !config.baseUrl) return { retried: 0 };
  const res = await pool.query(
    `SELECT * FROM sets_submission_outbox
      WHERE status IN ('pending', 'failed') AND attempts < $1
      ORDER BY updated_at ASC
      LIMIT 25`,
    [config.maxRetries]
  );
  let retried = 0;
  for (const row of res.rows) {
    await deliver(row);
    retried += 1;
  }
  return { retried };
}

function startRetryWorker() {
  if (!config.enabled || !config.baseUrl) return null;
  const timer = setInterval(() => {
    retryPending().catch((e) => console.error('[SETS] retry worker error:', e.message));
  }, config.retryIntervalMs);
  timer.unref?.();
  console.log(`[SETS] retry worker started (every ${config.retryIntervalMs}ms)`);
  return timer;
}

module.exports = { enqueueAndSend, retryPending, startRetryWorker, loadAuditContext };
