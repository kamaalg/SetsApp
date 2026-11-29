# HSE App - SETS Integration: Remaining Work

Status: the backend side of the SETS integration is implemented and tested against our local stub. It has not been tested against a real SETS server.

## A. Needs input from the SETS team (blocking)

1. Sandbox base URL and credentials (API key or OAuth2 client credentials) for the ingestion and analytics APIs.
2. Registered template codes and versions. SETS rejects unknown template_code + template_version. We currently send auto-generated codes: tpl_routine, tpl_fire_safety, tpl_equipment_integrity and tpl_s_t_m_sah_yoxlama (from "SETEM sahe yoxlama").
3. Site IDs. We send site_id as a slug of the free-text location (e.g. site_warehouse_a). Confirm SETS's real site IDs or a mapping.
4. Identifier formats. organization_id and submitted_by_user_id are our internal numeric IDs sent as strings. Confirm this is acceptable.
5. Scoring convention. max_score is the sum of weights of answered, non-N/A questions (not fixed at 100). Confirm or specify a 100-based scale.
6. Incidents. Decide whether incidents must be sent to SETS. If yes, agree on an endpoint and schema (not in the current spec).
7. Technical contact for joint testing (name, email, phone) - to be provided by the team.

## B. Our side - to do

1. Set the SETS_* environment variables (SETS_ENABLED=true, SETS_BASE_URL, auth) on the deployed backend.
2. Replace auto-generated template codes with the agreed ones (set checklists.template_code and template_version in the database).
3. Run the end-to-end test (scripts/e2e_sets_test.js) and one full submission per template against the SETS sandbox. Send the resulting JSON payloads to SETS.
4. Verify analytics: the dashboard overlays SETS metrics (GET /api/v1/analytics/checklists) onto local analytics.
5. If incidents are required: add an incident mapper and outbox, mirroring the checklist flow.
6. Optional: send evidence_urls (audits have no attachments today).
7. Optional: use the incremental GET /checklists/submissions sync endpoint (recommended in the spec).
8. Add automated tests (backend unit tests for the mapper and scoring; Flutter tests beyond the default widget test).
9. Mobile app: build with API_BASE_URL pointing at the deployed backend (default is localhost). Finish the organization settings screen (TODO in organization_settings_tab.dart).
10. Remove or change seed test accounts (e.g. giltex@test.com) before production, since the backend code is in a public repository.

## C. Already done

- POST /api/v1/checklists/submissions client with Bearer auth, X-Idempotency-Key, X-Request-Id, retry on 5xx and network errors, no retry on 4xx, and handling of 201 and 200+duplicate=true.
- Payload mapper: yes = weight, no = 0 and non-compliant, na excluded from max_score. Dates in UTC.
- Outbox table with retry worker, so a SETS outage never blocks audit completion.
- Local SETS stub (sets-stub/) that validates payloads and enforces idempotency.
- Analytics hybrid mode: local analytics plus SETS metrics when SETS is live.
- Render and Fly deployment configs.
