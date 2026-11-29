require('dotenv').config();

// Configuration for the SETS integration.
// See checklist_api_spesifikasiya_az.md for the contract.
//
// Operating modes:
//   SETS_ENABLED=false                  -> never call SETS; audits are still
//                                          recorded in the outbox as 'skipped'
//                                          so we can backfill later.
//   SETS_ENABLED=true,  SETS_BASE_URL='' -> in-process stub: payloads are built
//                                          + validated and marked 'sent'
//                                          (response.simulated=true). Lets the
//                                          app run fully before SETS is live.
//   SETS_ENABLED=true,  SETS_BASE_URL=...-> real HTTP to SETS (or our local
//                                          conformance stub).
const toBool = (v, def = false) =>
  v === undefined ? def : ['true', '1', 'yes'].includes(String(v).toLowerCase());

module.exports = {
  enabled: toBool(process.env.SETS_ENABLED, false),
  baseUrl: (process.env.SETS_BASE_URL || '').replace(/\/$/, ''),

  // Auth: 'api_key' (rotating key) or 'oauth2' (client credentials). Spec §Security.
  authMode: process.env.SETS_AUTH_MODE || 'api_key',
  apiKey: process.env.SETS_API_KEY || '',
  oauth: {
    tokenUrl: process.env.SETS_OAUTH_TOKEN_URL || '',
    clientId: process.env.SETS_OAUTH_CLIENT_ID || '',
    clientSecret: process.env.SETS_OAUTH_CLIENT_SECRET || '',
    scope: process.env.SETS_OAUTH_SCOPE || '',
  },

  timeoutMs: Number(process.env.SETS_TIMEOUT_MS || 10000),
  maxRetries: Number(process.env.SETS_MAX_RETRIES || 3),
  retryIntervalMs: Number(process.env.SETS_RETRY_INTERVAL_MS || 60000),

  // Fallback site id when an audit's location can't be slugified.
  defaultSiteId: process.env.SETS_DEFAULT_SITE_ID || 'site_default',
};
