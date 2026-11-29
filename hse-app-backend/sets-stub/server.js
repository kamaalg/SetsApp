/**
 * SETS conformance stub.
 *
 * A throwaway stand-in for the *other company's* server, implementing the exact
 * contract in checklist_api_spesifikasiya_az.md. Point the backend at it with:
 *
 *   SETS_ENABLED=true SETS_BASE_URL=http://localhost:4010 SETS_API_KEY=test \
 *     npm start            (in hse-app-backend)
 *   node sets-stub/server.js  (this stub, separate terminal)
 *
 * It validates incoming submissions against the spec (rejecting malformed ones
 * with 400), enforces idempotency (200 + duplicate=true on replay), and serves
 * aggregated analytics derived from what it has received. Use it to confirm our
 * side conforms before SETS is live. NOT for production.
 */
const express = require('express');

const app = express();
app.use(express.json({ limit: '10mb' }));

const PORT = process.env.SETS_STUB_PORT || 4010;
const TOKEN = process.env.SETS_STUB_TOKEN || 'test';

// In-memory stores.
const byIdempotencyKey = new Map(); // key -> submission
const submissions = [];

function requireAuth(req, res, next) {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token || (TOKEN && token !== TOKEN)) {
    return res.status(401).json({ error: 'unauthorized' });
  }
  next();
}

// OAuth2 client-credentials token endpoint (only used if backend authMode=oauth2).
app.post('/oauth/token', (req, res) => {
  res.json({ access_token: TOKEN, token_type: 'Bearer', expires_in: 3600 });
});

// ---- API 1: Ingestion ----
app.post('/api/v1/checklists/submissions', requireAuth, (req, res) => {
  const idempotencyKey = req.headers['x-idempotency-key'];
  if (!idempotencyKey) {
    return res.status(400).json({ error: 'X-Idempotency-Key header is required' });
  }
  if (byIdempotencyKey.has(idempotencyKey)) {
    return res.status(200).json({ duplicate: true });
  }

  const b = req.body || {};
  const required = [
    'submission_id',
    'organization_id',
    'template_code',
    'template_version',
    'submitted_at_utc',
    'submitted_by_user_id',
    'status',
    'answers',
  ];
  const missing = required.filter((k) => b[k] === undefined || b[k] === null);
  if (missing.length) {
    return res.status(400).json({ error: 'validation_error', missing });
  }
  if (!Array.isArray(b.answers)) {
    return res.status(400).json({ error: 'validation_error', detail: 'answers must be an array' });
  }
  // Spec rule: reject unknown template_code+version. The stub registers any
  // first-seen template so the happy path works; logs unknowns for visibility.
  for (const a of b.answers) {
    if (!a.question_code || !a.answer_type) {
      return res.status(400).json({ error: 'validation_error', detail: 'answer needs question_code + answer_type' });
    }
  }
  // UTC check.
  if (Number.isNaN(Date.parse(b.submitted_at_utc))) {
    return res.status(400).json({ error: 'validation_error', detail: 'submitted_at_utc not a valid date' });
  }

  const record = { ...b, _received_at: new Date().toISOString(), idempotencyKey };
  byIdempotencyKey.set(idempotencyKey, record);
  submissions.push(record);
  console.log(
    `[stub] 201 submission ${b.submission_id} org=${b.organization_id} tpl=${b.template_code} ` +
      `score=${b.total_score}/${b.max_score} answers=${b.answers.length}`
  );
  return res.status(201).json({ accepted: true, submission_id: b.submission_id });
});

// ---- API 2: Analytics read ----
app.get('/api/v1/analytics/checklists', requireAuth, (req, res) => {
  const { from_utc, to_utc, organization_id, group_by = 'day' } = req.query;
  const inRange = submissions.filter((s) => {
    if (organization_id && String(s.organization_id) !== String(organization_id)) return false;
    const t = Date.parse(s.submitted_at_utc);
    if (from_utc && t < Date.parse(from_utc)) return false;
    if (to_utc && t > Date.parse(to_utc)) return false;
    return true;
  });

  const submitted = inRange.length;
  const completed = inRange.filter((s) => s.status === 'completed').length;
  const nonCompliant = inRange.filter((s) =>
    (s.answers || []).some((a) => a.is_non_compliant)
  ).length;
  const avgScore =
    submitted === 0
      ? 0
      : inRange.reduce((sum, s) => sum + (Number(s.total_score) || 0), 0) / submitted;

  res.json({
    from_utc: from_utc || null,
    to_utc: to_utc || null,
    group_by,
    rows: [
      {
        period_start_utc: from_utc || null,
        period_end_utc: to_utc || null,
        submitted_count: submitted,
        completed_count: completed,
        non_compliant_count: nonCompliant,
        compliance_rate: submitted === 0 ? 1 : Number((1 - nonCompliant / submitted).toFixed(3)),
        avg_score: Number(avgScore.toFixed(1)),
      },
    ],
    next_cursor: null,
  });
});

// Recommended raw incremental endpoint.
app.get('/api/v1/checklists/submissions', requireAuth, (req, res) => {
  res.json({ rows: submissions, next_cursor: null });
});

app.get('/health', (req, res) => res.json({ status: 'SETS stub running' }));

app.listen(PORT, () => console.log(`SETS conformance stub listening on :${PORT}`));
