const express = require('express');
const router = express.Router();
const pool = require('../config/database');
const {
  verifyToken,
  isAuditor,
  isAdminOrOrgAdmin,
  canAccessOrganization,
} = require('../middleware/auth');
const { v4: uuidv4 } = require('uuid');
const setsOutbox = require('../services/setsOutbox');

// Create audit report
router.post('/', verifyToken, isAuditor, async (req, res) => {
  try {
    const {
      title,
      description,
      checklistId,
      organizationId,
      responses,
      inspectionDate,
      location,
      inspectionType,
      additionalData,
    } = req.body;
    const userId = req.user.id;

    if (!canAccessOrganization(req, organizationId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    if (!inspectionDate || !location || !inspectionType) {
      return res.status(400).json({
        success: false,
        message: 'Inspection date, location, and type are required',
      });
    }

    const configResult = await pool.query(
      `SELECT locations, inspection_types
       FROM organization_inspection_configs
       WHERE organization_id = $1`,
      [organizationId]
    );

    if (configResult.rows.length > 0) {
      const allowedLocations = configResult.rows[0].locations || [];
      const allowedTypes = configResult.rows[0].inspection_types || [];

      if (!allowedLocations.includes(location)) {
        return res.status(400).json({
          success: false,
          message: 'Invalid location for this organization',
        });
      }

      if (!allowedTypes.includes(inspectionType)) {
        return res.status(400).json({
          success: false,
          message: 'Invalid inspection type for this organization',
        });
      }
    }

    let effectiveChecklistId = checklistId || null;
    if (effectiveChecklistId) {
      const checklistValidation = await pool.query(
        `SELECT id
         FROM checklists
         WHERE id = $1 AND organization_id = $2`,
        [effectiveChecklistId, organizationId]
      );

      if (checklistValidation.rows.length === 0) {
        return res.status(400).json({
          success: false,
          message: 'Selected checklist is invalid for this organization',
        });
      }
    } else {
      const defaultChecklistResult = await pool.query(
        `SELECT id
         FROM checklists
         WHERE organization_id = $1
           AND (checklist_type = $2 OR checklist_type IS NULL)
         ORDER BY created_at ASC
         LIMIT 1`,
        [organizationId, inspectionType]
      );

      if (defaultChecklistResult.rows.length === 0) {
        const fallbackChecklistResult = await pool.query(
          `SELECT id
           FROM checklists
           WHERE organization_id = $1
           ORDER BY created_at ASC
           LIMIT 1`,
          [organizationId]
        );

        if (fallbackChecklistResult.rows.length === 0) {
          return res.status(400).json({
            success: false,
            message: 'No checklist configured for this organization',
          });
        }

        effectiveChecklistId = fallbackChecklistResult.rows[0].id;
      } else {
        effectiveChecklistId = defaultChecklistResult.rows[0].id;
      }
    }

    const auditId = uuidv4();
    const result = await pool.query(
      `INSERT INTO audit_reports 
       (id, title, description, inspection_date, location, inspection_type, additional_data, status, checklist_id, user_id, organization_id, created_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7::jsonb, $8, $9, $10, $11, NOW())
       RETURNING *`,
      [
        auditId,
        title,
        description,
        inspectionDate,
        location,
        inspectionType,
        JSON.stringify(additionalData || {}),
        'in_progress',
        effectiveChecklistId,
        userId,
        organizationId,
      ]
    );

    // Store checklist responses
    if (Array.isArray(responses) && responses.length > 0) {
      for (const response of responses) {
        await pool.query(
          `INSERT INTO audit_responses 
           (audit_id, checklist_item_id, response, notes) 
           VALUES ($1, $2, $3, $4)`,
          [auditId, response.itemId, response.response, response.notes]
        );
      }
    }

    res.status(201).json({ success: true, audit: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get all checks for a given inspection (grouped by section)
router.get('/:id/checks', verifyToken, async (req, res) => {
  try {
    const { id } = req.params;

    const auditResult = await pool.query(
      `SELECT ar.*, c.title AS checklist_title
       FROM audit_reports ar
       LEFT JOIN checklists c ON ar.checklist_id = c.id
       WHERE ar.id = $1`,
      [id]
    );

    if (auditResult.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Inspection not found' });
    }

    const inspection = auditResult.rows[0];
    if (!inspection.checklist_id) {
      return res.status(400).json({
        success: false,
        message: 'Inspection has no checklist assigned',
      });
    }

    // Get sections with their items
    const sectionsResult = await pool.query(
      `SELECT
        cs.id AS section_id,
        cs.title AS section_title,
        cs.order_index AS section_order,
        ci.id AS check_id,
        ci.item_text,
        ci.order_index AS check_order,
        ar.response,
        ar.notes,
        aa.id AS action_id,
        aa.action_date,
        aa.responsible_person,
        aa.description AS action_description,
        aa.priority
       FROM checklist_sections cs
       LEFT JOIN checklist_items ci ON ci.section_id = cs.id
       LEFT JOIN audit_responses ar
         ON ar.checklist_item_id = ci.id AND ar.audit_id = $1
       LEFT JOIN audit_actions aa
         ON aa.checklist_item_id = ci.id AND aa.audit_id = $1
       WHERE cs.checklist_id = $2
       ORDER BY cs.order_index ASC, ci.order_index ASC`,
      [id, inspection.checklist_id]
    );

    // Group by section
    const sections = {};
    for (const row of sectionsResult.rows) {
      if (!sections[row.section_id]) {
        sections[row.section_id] = {
          id: row.section_id,
          title: row.section_title,
          orderIndex: row.section_order,
          checks: []
        };
      }
      
      if (row.check_id) {
        const action = row.action_id ? {
          id: row.action_id,
          actionDate: row.action_date,
          responsiblePerson: row.responsible_person,
          description: row.action_description,
          priority: row.priority
        } : null;

        sections[row.section_id].checks.push({
          id: row.check_id,
          name: row.item_text,
          orderIndex: row.check_order,
          response: row.response,
          notes: row.notes,
          action: action
        });
      }
    }

    const sectionsArray = Object.values(sections).sort((a, b) => a.orderIndex - b.orderIndex);

    res.json({
      success: true,
      inspection,
      sections: sectionsArray,
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Submit or update a single check response
router.post('/:id/checks/:itemId/response', verifyToken, isAuditor, async (req, res) => {
  const client = await pool.connect();

  try {
    const { id, itemId } = req.params;
    const { response, notes, action } = req.body;

    if (!['yes', 'no', 'na'].includes(response)) {
      return res.status(400).json({
        success: false,
        message: 'Response must be yes, no, or na',
      });
    }

    await client.query('BEGIN');

    await client.query(
      `INSERT INTO audit_responses (audit_id, checklist_item_id, response, notes)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (audit_id, checklist_item_id)
       DO UPDATE SET response = EXCLUDED.response, notes = EXCLUDED.notes`,
      [id, itemId, response, notes || null]
    );

    if (response === 'no') {
      if (!action || !action.date || !action.responsiblePerson || !action.description || !action.priority) {
        await client.query('ROLLBACK');
        return res.status(400).json({
          success: false,
          message: 'Action (date, responsible person, description, priority) is required when response is no',
        });
      }

      await client.query(
        `DELETE FROM audit_actions WHERE audit_id = $1 AND checklist_item_id = $2`,
        [id, itemId]
      );

      await client.query(
        `INSERT INTO audit_actions
         (audit_id, checklist_item_id, action_date, responsible_person, description, priority)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        [
          id,
          itemId,
          action.date,
          action.responsiblePerson,
          action.description,
          action.priority,
        ]
      );
    } else {
      await client.query(
        `DELETE FROM audit_actions WHERE audit_id = $1 AND checklist_item_id = $2`,
        [id, itemId]
      );
    }

    await client.query('COMMIT');
    res.json({ success: true, message: 'Check response saved' });
  } catch (error) {
    await client.query('ROLLBACK');
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  } finally {
    client.release();
  }
});

// Complete inspection after all checks are answered
router.post('/:id/complete', verifyToken, isAuditor, async (req, res) => {
  try {
    const { id } = req.params;

    const inspectionResult = await pool.query(
      'SELECT checklist_id FROM audit_reports WHERE id = $1',
      [id]
    );

    if (inspectionResult.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Inspection not found' });
    }

    const checklistId = inspectionResult.rows[0].checklist_id;
    if (!checklistId) {
      return res.status(400).json({
        success: false,
        message: 'Inspection has no checklist assigned',
      });
    }

    const totalChecksResult = await pool.query(
      'SELECT COUNT(*)::int AS total FROM checklist_items WHERE checklist_id = $1',
      [checklistId]
    );

    const answeredChecksResult = await pool.query(
      `SELECT COUNT(*)::int AS answered
       FROM audit_responses ar
       JOIN checklist_items ci ON ci.id = ar.checklist_item_id
       WHERE ar.audit_id = $1 AND ci.checklist_id = $2`,
      [id, checklistId]
    );

    const total = totalChecksResult.rows[0].total;
    const answered = answeredChecksResult.rows[0].answered;

    if (total === 0) {
      return res.status(400).json({
        success: false,
        message: 'This checklist has no checks configured',
      });
    }

    if (answered < total) {
      return res.status(400).json({
        success: false,
        message: `Inspection is incomplete. ${answered}/${total} checks answered`,
      });
    }

    const updateResult = await pool.query(
      `UPDATE audit_reports
       SET status = 'completed', completed_at = NOW()
       WHERE id = $1
       RETURNING *`,
      [id]
    );

    // Push the completed checklist to SETS (spec API 1). Never blocks/breaks
    // completion — failures are recorded in the outbox and retried in the
    // background.
    const setsPush = await setsOutbox.enqueueAndSend(id);

    res.json({ success: true, inspection: updateResult.rows[0], setsPush });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get organization-specific inspection options
router.get('/options/:orgId', verifyToken, async (req, res) => {
  try {
    const { orgId } = req.params;

    if (!canAccessOrganization(req, orgId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      `SELECT locations, inspection_types, additional_fields
       FROM organization_inspection_configs
       WHERE organization_id = $1`,
      [orgId]
    );

    const checklistResult = await pool.query(
      `SELECT
         c.id,
         c.title,
         c.description,
         COALESCE(c.checklist_type, 'General Inspection') AS checklist_type,
         COUNT(ci.id)::int AS question_count
       FROM checklists c
       LEFT JOIN checklist_items ci ON ci.checklist_id = c.id
       WHERE c.organization_id = $1
       GROUP BY c.id, c.title, c.description, c.checklist_type
       ORDER BY c.created_at ASC`,
      [orgId]
    );

    if (result.rows.length === 0) {
      return res.json({
        success: true,
        options: {
          locations: ['Main Site'],
          inspectionTypes: ['General Inspection'],
          additionalFields: [],
          checklists: checklistResult.rows,
        },
      });
    }

    const row = result.rows[0];
    res.json({
      success: true,
      options: {
        locations: row.locations || [],
        inspectionTypes: row.inspection_types || [],
        additionalFields: row.additional_fields || [],
        checklists: checklistResult.rows,
      },
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Update organization-specific inspection options (admin)
router.put('/options/:orgId', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { orgId } = req.params;
    const { locations = [], inspectionTypes = [], additionalFields = [] } = req.body;

    if (!canAccessOrganization(req, orgId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      `INSERT INTO organization_inspection_configs
       (organization_id, locations, inspection_types, additional_fields, updated_at)
       VALUES ($1, $2::jsonb, $3::jsonb, $4::jsonb, NOW())
       ON CONFLICT (organization_id)
       DO UPDATE SET
         locations = EXCLUDED.locations,
         inspection_types = EXCLUDED.inspection_types,
         additional_fields = EXCLUDED.additional_fields,
         updated_at = NOW()
       RETURNING *`,
      [
        orgId,
        JSON.stringify(locations),
        JSON.stringify(inspectionTypes),
        JSON.stringify(additionalFields),
      ]
    );

    res.json({ success: true, config: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get audits for organization
router.get('/organization/:orgId', verifyToken, async (req, res) => {
  try {
    const { orgId } = req.params;

    if (!canAccessOrganization(req, orgId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      `SELECT ar.*, u.first_name, u.last_name, c.title as checklist_title
       FROM audit_reports ar
       JOIN users u ON ar.user_id = u.id
       LEFT JOIN checklists c ON ar.checklist_id = c.id
       WHERE ar.organization_id = $1
       ORDER BY ar.created_at DESC`,
      [orgId]
    );

    res.json({ success: true, audits: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get audit details
router.get('/:id', verifyToken, async (req, res) => {
  try {
    const { id } = req.params;
    const result = await pool.query(
      `SELECT ar.*, u.first_name, u.last_name, c.title as checklist_title
       FROM audit_reports ar
       JOIN users u ON ar.user_id = u.id
       LEFT JOIN checklists c ON ar.checklist_id = c.id
       WHERE ar.id = $1`,
      [id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Audit not found' });
    }

    if (!canAccessOrganization(req, result.rows[0].organization_id)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const responses = await pool.query(
      'SELECT * FROM audit_responses WHERE audit_id = $1',
      [id]
    );

    res.json({ success: true, audit: result.rows[0], responses: responses.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

module.exports = router;
