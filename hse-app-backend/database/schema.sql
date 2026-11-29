-- Organizations table
CREATE TABLE IF NOT EXISTS organizations (
  id SERIAL PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  description TEXT,
  notification_email VARCHAR(255),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Users table
CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  email VARCHAR(255) UNIQUE NOT NULL,
  password VARCHAR(255) NOT NULL,
  first_name VARCHAR(255) NOT NULL,
  last_name VARCHAR(255) NOT NULL,
  role VARCHAR(50) DEFAULT 'auditor' CHECK (role IN ('admin', 'org_admin', 'auditor')),
  organization_id INTEGER REFERENCES organizations(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Incidents table
CREATE TABLE IF NOT EXISTS incidents (
  id UUID PRIMARY KEY,
  title VARCHAR(255) NOT NULL,
  description TEXT,
  severity VARCHAR(50) CHECK (severity IN ('low', 'medium', 'high', 'critical')),
  location VARCHAR(255),
  status VARCHAR(50) DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'resolved', 'closed')),
  user_id INTEGER REFERENCES users(id),
  organization_id INTEGER REFERENCES organizations(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Incident attachments
CREATE TABLE IF NOT EXISTS incident_attachments (
  id SERIAL PRIMARY KEY,
  incident_id UUID REFERENCES incidents(id) ON DELETE CASCADE,
  file_url TEXT,
  file_name VARCHAR(255),
  uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Checklists table
CREATE TABLE IF NOT EXISTS checklists (
  id UUID PRIMARY KEY,
  title VARCHAR(255) NOT NULL,
  description TEXT,
  checklist_type VARCHAR(100) DEFAULT 'General Inspection',
  organization_id INTEGER REFERENCES organizations(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Checklist sections (categories like "Health Check", "Fire Check")
CREATE TABLE IF NOT EXISTS checklist_sections (
  id SERIAL PRIMARY KEY,
  checklist_id UUID REFERENCES checklists(id) ON DELETE CASCADE,
  title VARCHAR(255) NOT NULL,
  order_index INTEGER
);

-- Checklist items (specific checks within sections)
CREATE TABLE IF NOT EXISTS checklist_items (
  id SERIAL PRIMARY KEY,
  checklist_id UUID REFERENCES checklists(id) ON DELETE CASCADE,
  section_id INTEGER REFERENCES checklist_sections(id) ON DELETE CASCADE,
  item_text TEXT NOT NULL,
  order_index INTEGER
);

-- Audit reports table
CREATE TABLE IF NOT EXISTS audit_reports (
  id UUID PRIMARY KEY,
  title VARCHAR(255) NOT NULL,
  description TEXT,
  inspection_date DATE,
  location VARCHAR(255),
  inspection_type VARCHAR(255),
  additional_data JSONB DEFAULT '{}'::jsonb,
  status VARCHAR(50) DEFAULT 'in_progress' CHECK (status IN ('in_progress', 'completed')),
  completed_at TIMESTAMP,
  checklist_id UUID REFERENCES checklists(id),
  user_id INTEGER REFERENCES users(id),
  organization_id INTEGER REFERENCES organizations(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Organization inspection configuration
CREATE TABLE IF NOT EXISTS organization_inspection_configs (
  id SERIAL PRIMARY KEY,
  organization_id INTEGER UNIQUE REFERENCES organizations(id) ON DELETE CASCADE,
  locations JSONB NOT NULL DEFAULT '[]'::jsonb,
  inspection_types JSONB NOT NULL DEFAULT '[]'::jsonb,
  additional_fields JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Audit responses
CREATE TABLE IF NOT EXISTS audit_responses (
  id SERIAL PRIMARY KEY,
  audit_id UUID REFERENCES audit_reports(id) ON DELETE CASCADE,
  checklist_item_id INTEGER REFERENCES checklist_items(id),
  response VARCHAR(50) CHECK (response IN ('yes', 'no', 'na')),
  notes TEXT
);

-- Actions for unsatisfied checklist responses
CREATE TABLE IF NOT EXISTS audit_actions (
  id SERIAL PRIMARY KEY,
  audit_id UUID REFERENCES audit_reports(id) ON DELETE CASCADE,
  checklist_item_id INTEGER REFERENCES checklist_items(id) ON DELETE CASCADE,
  action_date DATE NOT NULL,
  responsible_person VARCHAR(255) NOT NULL,
  description TEXT NOT NULL,
  priority VARCHAR(20) NOT NULL CHECK (priority IN ('low', 'medium', 'high', 'critical')),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_incidents_org ON incidents(organization_id);
CREATE INDEX IF NOT EXISTS idx_incidents_user ON incidents(user_id);
CREATE INDEX IF NOT EXISTS idx_incidents_created ON incidents(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audits_org ON audit_reports(organization_id);
CREATE INDEX IF NOT EXISTS idx_audits_user ON audit_reports(user_id);
CREATE INDEX IF NOT EXISTS idx_checklists_org ON checklists(organization_id);
CREATE INDEX IF NOT EXISTS idx_users_org ON users(organization_id);

-- Backward-compatible schema upgrades for existing databases
ALTER TABLE audit_reports ADD COLUMN IF NOT EXISTS inspection_date DATE;
ALTER TABLE audit_reports ADD COLUMN IF NOT EXISTS location VARCHAR(255);
ALTER TABLE audit_reports ADD COLUMN IF NOT EXISTS inspection_type VARCHAR(255);
ALTER TABLE audit_reports ADD COLUMN IF NOT EXISTS additional_data JSONB DEFAULT '{}'::jsonb;
ALTER TABLE audit_reports ADD COLUMN IF NOT EXISTS status VARCHAR(50) DEFAULT 'in_progress';
ALTER TABLE audit_reports ADD COLUMN IF NOT EXISTS completed_at TIMESTAMP;
ALTER TABLE checklists ADD COLUMN IF NOT EXISTS checklist_type VARCHAR(100) DEFAULT 'General Inspection';

CREATE INDEX IF NOT EXISTS idx_org_inspection_config_org
  ON organization_inspection_configs(organization_id);
CREATE INDEX IF NOT EXISTS idx_audit_actions_audit
  ON audit_actions(audit_id);
CREATE UNIQUE INDEX IF NOT EXISTS idx_audit_responses_unique
  ON audit_responses(audit_id, checklist_item_id);

-- ============================================================================
-- SETS integration (see checklist_api_spesifikasiya_az.md)
-- Our backend is the CLIENT that pushes completed audits to the SETS ingestion
-- API and reads the SETS analytics API. These columns let us emit a payload
-- that conforms to that spec. The outbox table makes delivery reliable.
-- ============================================================================

-- template_code + template_version map a checklist to a SETS-registered template.
-- SETS rejects unknown template_code+version, so these must be stable.
ALTER TABLE checklists ADD COLUMN IF NOT EXISTS template_code VARCHAR(100);
ALTER TABLE checklists ADD COLUMN IF NOT EXISTS template_version VARCHAR(20) DEFAULT '1';

-- question_code is the stable per-question identifier SETS expects.
-- weight drives scoring (yes = full weight, no = 0, na = excluded).
ALTER TABLE checklist_items ADD COLUMN IF NOT EXISTS question_code VARCHAR(100);
ALTER TABLE checklist_items ADD COLUMN IF NOT EXISTS weight INTEGER DEFAULT 1;

-- Backfill sensible defaults for existing rows (deterministic + stable).
UPDATE checklists
  SET template_code = 'tpl_' || lower(regexp_replace(COALESCE(NULLIF(checklist_type, ''), title, 'general'), '[^a-zA-Z0-9]+', '_', 'g'))
  WHERE template_code IS NULL;
UPDATE checklists SET template_version = '1' WHERE template_version IS NULL;
UPDATE checklist_items SET question_code = 'q_' || id WHERE question_code IS NULL;
UPDATE checklist_items SET weight = 1 WHERE weight IS NULL;

-- Outbox: one row per audit we need to deliver to SETS. status transitions:
-- pending -> sent | duplicate | failed. idempotency_key is reused on retry so
-- SETS never double-counts (spec: Idempotency mütləqdir).
CREATE TABLE IF NOT EXISTS sets_submission_outbox (
  id SERIAL PRIMARY KEY,
  audit_id UUID UNIQUE REFERENCES audit_reports(id) ON DELETE CASCADE,
  idempotency_key VARCHAR(255) UNIQUE NOT NULL,
  payload JSONB NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'sent', 'duplicate', 'failed', 'skipped')),
  attempts INTEGER NOT NULL DEFAULT 0,
  http_status INTEGER,
  last_error TEXT,
  response JSONB,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sets_outbox_status
  ON sets_submission_outbox(status, updated_at);
