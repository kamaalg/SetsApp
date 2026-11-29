const config = require('../config/sets');

// Cached OAuth2 token (client-credentials grant).
let cachedToken = null; // { value, expiresAt }

async function getAuthHeader() {
  if (config.authMode === 'oauth2') {
    const now = Date.now();
    if (cachedToken && cachedToken.expiresAt - 60000 > now) {
      return `Bearer ${cachedToken.value}`;
    }
    const body = new URLSearchParams({
      grant_type: 'client_credentials',
      client_id: config.oauth.clientId,
      client_secret: config.oauth.clientSecret,
    });
    if (config.oauth.scope) body.set('scope', config.oauth.scope);

    const res = await fetch(config.oauth.tokenUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body,
    });
    if (!res.ok) {
      throw new Error(`SETS OAuth token request failed: ${res.status}`);
    }
    const json = await res.json();
    cachedToken = {
      value: json.access_token,
      expiresAt: Date.now() + (json.expires_in || 3600) * 1000,
    };
    return `Bearer ${cachedToken.value}`;
  }
  // api_key mode: rotating bearer token.
  return `Bearer ${config.apiKey}`;
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function fetchWithTimeout(url, options) {
  const controller = new AbortController();
  const t = setTimeout(() => controller.abort(), config.timeoutMs);
  try {
    return await fetch(url, { ...options, signal: controller.signal });
  } finally {
    clearTimeout(t);
  }
}

/**
 * POST a completed checklist submission to SETS' ingestion API.
 * Implements spec API 1: idempotency, retry on 5xx/network, no retry on 4xx,
 * and the 200+duplicate semantics.
 *
 * @returns {Promise<{ok, status, duplicate, simulated?, body?, error?}>}
 */
async function submitChecklist(payload, { idempotencyKey, requestId }) {
  // In-process stub: no SETS yet. Payload is already built + validated by the
  // mapper; we treat it as accepted so the rest of the app runs.
  if (!config.baseUrl) {
    return { ok: true, status: 201, duplicate: false, simulated: true };
  }

  const url = `${config.baseUrl}/api/v1/checklists/submissions`;
  let lastError = null;

  for (let attempt = 1; attempt <= config.maxRetries; attempt++) {
    try {
      const res = await fetchWithTimeout(url, {
        method: 'POST',
        headers: {
          Authorization: await getAuthHeader(),
          'X-Idempotency-Key': idempotencyKey,
          'X-Request-Id': requestId,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(payload),
      });

      let body = null;
      try {
        body = await res.json();
      } catch {
        body = null;
      }

      if (res.status === 201) return { ok: true, status: 201, duplicate: false, body };
      if (res.status === 200) {
        return { ok: true, status: 200, duplicate: body?.duplicate === true, body };
      }
      // 4xx: client/validation/auth error — do not retry.
      if (res.status >= 400 && res.status < 500) {
        return {
          ok: false,
          status: res.status,
          duplicate: false,
          body,
          error: `SETS rejected submission (${res.status})`,
        };
      }
      // 5xx: retryable.
      lastError = `SETS server error (${res.status})`;
    } catch (err) {
      lastError = err.name === 'AbortError' ? 'SETS request timed out' : err.message;
    }

    if (attempt < config.maxRetries) {
      await sleep(Math.min(1000 * 2 ** (attempt - 1), 8000)); // 1s, 2s, 4s...
    }
  }

  return { ok: false, status: 0, duplicate: false, error: lastError };
}

/**
 * GET aggregated checklist analytics from SETS (spec API 2).
 * @param {object} params - { from_utc, to_utc, organization_id, site_id, template_code, group_by, page_size, cursor }
 */
async function fetchAnalytics(params) {
  if (!config.baseUrl) {
    return { ok: false, simulated: true, error: 'SETS_BASE_URL not configured' };
  }
  const qs = new URLSearchParams(
    Object.entries(params).filter(([, v]) => v !== undefined && v !== null && v !== '')
  );
  const url = `${config.baseUrl}/api/v1/analytics/checklists?${qs.toString()}`;
  try {
    const res = await fetchWithTimeout(url, {
      method: 'GET',
      headers: { Authorization: await getAuthHeader(), Accept: 'application/json' },
    });
    if (!res.ok) {
      return { ok: false, status: res.status, error: `SETS analytics error (${res.status})` };
    }
    return { ok: true, status: res.status, body: await res.json() };
  } catch (err) {
    return { ok: false, status: 0, error: err.name === 'AbortError' ? 'SETS request timed out' : err.message };
  }
}

module.exports = { submitChecklist, fetchAnalytics };
