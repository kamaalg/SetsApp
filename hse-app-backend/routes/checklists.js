const express = require('express');
const router = express.Router();
const pool = require('../config/database');
const {
  verifyToken,
  isAdminOrOrgAdmin,
  canAccessOrganization,
} = require('../middleware/auth');
const { v4: uuidv4 } = require('uuid');

async function getChecklistOrganizationId(checklistId) {
  const checklistResult = await pool.query(
    'SELECT organization_id FROM checklists WHERE id = $1',
    [checklistId]
  );
  if (checklistResult.rows.length === 0) return null;
  return checklistResult.rows[0].organization_id;
}

// Get checklists for organization
router.get('/organization/:orgId', verifyToken, async (req, res) => {
  try {
    const { orgId } = req.params;
    const { inspectionType } = req.query;

    if (!canAccessOrganization(req, orgId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    let result;
    if (inspectionType) {
      result = await pool.query(
        `SELECT *
         FROM checklists
         WHERE organization_id = $1
           AND (checklist_type = $2 OR checklist_type IS NULL)
         ORDER BY created_at DESC`,
        [orgId, inspectionType]
      );
    } else {
      result = await pool.query(
        'SELECT * FROM checklists WHERE organization_id = $1 ORDER BY created_at DESC',
        [orgId]
      );
    }

    res.json({ success: true, checklists: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get checklist with items
router.get('/:id', verifyToken, async (req, res) => {
  try {
    const { id } = req.params;
    const result = await pool.query(
      'SELECT * FROM checklists WHERE id = $1',
      [id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Checklist not found' });
    }

    if (!canAccessOrganization(req, result.rows[0].organization_id)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const items = await pool.query(
      'SELECT * FROM checklist_items WHERE checklist_id = $1 ORDER BY order_index',
      [id]
    );

    res.json({ success: true, checklist: result.rows[0], items: items.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Add checklist item (Admin only)
router.post('/:id/items', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const { itemText, orderIndex } = req.body;

    if (!itemText || itemText.trim().length === 0) {
      return res
        .status(400)
        .json({ success: false, message: 'itemText is required' });
    }

    const organizationId = await getChecklistOrganizationId(id);
    if (!organizationId) {
      return res
        .status(404)
        .json({ success: false, message: 'Checklist not found' });
    }

    if (!canAccessOrganization(req, organizationId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      `INSERT INTO checklist_items (checklist_id, section_id, item_text, order_index)
       VALUES ($1, NULL, $2, $3)
       RETURNING *`,
      [id, itemText.trim(), orderIndex ?? 0]
    );

    res.status(201).json({ success: true, item: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Create checklist (Admin only)
router.post('/', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { title, description, organizationId, items, checklistType } = req.body;
    const checklistId = uuidv4();

    if (!canAccessOrganization(req, organizationId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      `INSERT INTO checklists
       (id, title, description, checklist_type, organization_id, created_at)
       VALUES ($1, $2, $3, $4, $5, NOW())
       RETURNING *`,
      [checklistId, title, description, checklistType || 'General Inspection', organizationId]
    );

    // Add items
    if (items && items.length > 0) {
      for (let i = 0; i < items.length; i++) {
        await pool.query(
          'INSERT INTO checklist_items (checklist_id, item_text, order_index) VALUES ($1, $2, $3)',
          [checklistId, items[i], i]
        );
      }
    }

    res.status(201).json({ success: true, checklist: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Update checklist
router.put('/:id', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const { title, description, checklistType } = req.body;

    const organizationId = await getChecklistOrganizationId(id);
    if (!organizationId) {
      return res.status(404).json({ success: false, message: 'Checklist not found' });
    }

    if (!canAccessOrganization(req, organizationId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      'UPDATE checklists SET title = $1, description = $2, checklist_type = $3 WHERE id = $4 RETURNING *',
      [title, description, checklistType || 'General Inspection', id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Checklist not found' });
    }

    res.json({ success: true, checklist: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Update checklist item (Admin only)
router.put('/:id/items/:itemId', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { id, itemId } = req.params;
    const { itemText, orderIndex } = req.body;

    if (!itemText || itemText.trim().length === 0) {
      return res
        .status(400)
        .json({ success: false, message: 'itemText is required' });
    }

    const organizationId = await getChecklistOrganizationId(id);
    if (!organizationId) {
      return res
        .status(404)
        .json({ success: false, message: 'Checklist not found' });
    }

    if (!canAccessOrganization(req, organizationId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      `UPDATE checklist_items
       SET item_text = $1, order_index = $2
       WHERE id = $3 AND checklist_id = $4
       RETURNING *`,
      [itemText.trim(), orderIndex ?? 0, itemId, id]
    );

    if (result.rows.length === 0) {
      return res
        .status(404)
        .json({ success: false, message: 'Checklist item not found' });
    }

    res.json({ success: true, item: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Delete checklist
router.delete('/:id', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { id } = req.params;

    const organizationId = await getChecklistOrganizationId(id);
    if (!organizationId) {
      return res
        .status(404)
        .json({ success: false, message: 'Checklist not found' });
    }
    if (!canAccessOrganization(req, organizationId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    // Delete audit_responses first (references checklist_items)
    await pool.query(
      `DELETE FROM audit_responses
       WHERE checklist_item_id IN (
         SELECT id FROM checklist_items WHERE checklist_id = $1
       )`,
      [id]
    );
    // Delete audit_actions (references checklist_items)
    await pool.query(
      `DELETE FROM audit_actions
       WHERE checklist_item_id IN (
         SELECT id FROM checklist_items WHERE checklist_id = $1
       )`,
      [id]
    );
    // Delete audit_reports (references checklists)
    await pool.query('DELETE FROM audit_reports WHERE checklist_id = $1', [id]);
    // Delete checklist items
    await pool.query('DELETE FROM checklist_items WHERE checklist_id = $1', [id]);
    // Delete checklist sections
    await pool.query('DELETE FROM checklist_sections WHERE checklist_id = $1', [id]);
    // Delete the checklist
    const result = await pool.query(
      'DELETE FROM checklists WHERE id = $1 RETURNING id, title',
      [id]
    );

    if (result.rows.length === 0) {
      return res
        .status(404)
        .json({ success: false, message: 'Checklist not found' });
    }

    res.json({ success: true, deletedChecklist: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Delete checklist item (Admin only)
router.delete('/:id/items/:itemId', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { id, itemId } = req.params;

    const organizationId = await getChecklistOrganizationId(id);
    if (!organizationId) {
      return res
        .status(404)
        .json({ success: false, message: 'Checklist not found' });
    }

    if (!canAccessOrganization(req, organizationId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      `DELETE FROM checklist_items
       WHERE id = $1 AND checklist_id = $2
       RETURNING id, checklist_id`,
      [itemId, id]
    );

    if (result.rows.length === 0) {
      return res
        .status(404)
        .json({ success: false, message: 'Checklist item not found' });
    }

    res.json({ success: true, deletedItem: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

module.exports = router;
