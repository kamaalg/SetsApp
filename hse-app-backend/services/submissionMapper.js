const config = require('../config/sets');

// Turn an arbitrary string into a stable slug (lowercase, _-separated).
function slugify(value, fallback) {
  const s = String(value || '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '');
  return s || fallback;
}

function toUtcIso(value) {
  // Postgres timestamps come back as Date or string; normalise to UTC ISO (spec: all dates UTC).
  if (!value) return new Date().toISOString();
  const d = value instanceof Date ? value : new Date(value);
  return d.toISOString();
}

// Map our yes/no/na response to the spec answer shape.
// na is excluded from scoring; no is non-compliant and scores 0.
function mapAnswer(item, response) {
  const weight = Number(item.weight || 1);
  const value = response.response; // 'yes' | 'no' | 'na'
  const isNa = value === 'na';
  const isNonCompliant = value === 'no';
  const score = value === 'yes' ? weight : 0;

  const answer = {
    question_code: item.question_code || `q_${item.id}`,
    answer_type: 'choice',
    answer_value: value,
    score,
    is_non_compliant: isNonCompliant,
  };
  if (response.notes) answer.comment = response.notes;
  // evidence_urls: audits carry no attachments today; omit (optional in spec).
  return { answer, weight, isNa };
}

/**
 * Build the spec-conformant ingestion payload (API 1) for a completed audit.
 *
 * @param {object} ctx
 *   ctx.audit     - audit_reports row (id, organization_id, user_id, location, completed_at, status)
 *   ctx.checklist - checklists row (template_code, template_version, title, checklist_type)
 *   ctx.items     - checklist_items rows (id, question_code, weight, item_text)
 *   ctx.responses - audit_responses rows (checklist_item_id, response, notes)
 * @returns {{ payload, idempotencyKey }}
 */
function buildSubmissionPayload({ audit, checklist, items, responses }) {
  const responseByItem = new Map(responses.map((r) => [Number(r.checklist_item_id), r]));

  const answers = [];
  let totalScore = 0;
  let maxScore = 0;

  for (const item of items) {
    const response = responseByItem.get(Number(item.id));
    if (!response) continue; // unanswered item — skip
    const { answer, weight, isNa } = mapAnswer(item, response);
    answers.push(answer);
    if (!isNa) {
      maxScore += weight;
      totalScore += answer.score;
    }
  }

  const templateCode =
    checklist.template_code ||
    `tpl_${slugify(checklist.checklist_type || checklist.title, 'general')}`;
  const templateVersion = String(checklist.template_version || '1');

  const payload = {
    submission_id: audit.id,
    organization_id: String(audit.organization_id),
    site_id: audit.location ? `site_${slugify(audit.location, 'default')}` : config.defaultSiteId,
    template_code: templateCode,
    template_version: templateVersion,
    submitted_at_utc: toUtcIso(audit.completed_at || audit.created_at),
    submitted_by_user_id: String(audit.user_id),
    status: audit.status === 'completed' ? 'completed' : audit.status,
    total_score: totalScore,
    max_score: maxScore,
    answers,
  };

  // Stable idempotency key per audit so retries never double-count (spec rule).
  const idempotencyKey = `audit_${audit.id}`;

  return { payload, idempotencyKey };
}

module.exports = { buildSubmissionPayload, slugify, toUtcIso };
