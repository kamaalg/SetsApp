const express = require('express');
const router = express.Router();
const pool = require('../config/database');
const { verifyToken, isAuditor, canAccessOrganization } = require('../middleware/auth');
const { sendEmail } = require('../config/email');
const { v4: uuidv4 } = require('uuid');

// Create incident
router.post('/', verifyToken, isAuditor, async (req, res) => {
  try {
    const { title, description, severity, location, organizationId, attachments } = req.body;
    const userId = req.user.id;

    if (!canAccessOrganization(req, organizationId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const incidentId = uuidv4();
    const result = await pool.query(
      `INSERT INTO incidents 
       (id, title, description, severity, location, user_id, organization_id, status, created_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, NOW())
       RETURNING *`,
      [incidentId, title, description, severity, location, userId, organizationId, 'open']
    );

    // Store attachments
    if (attachments && attachments.length > 0) {
      for (const attachment of attachments) {
        await pool.query(
          'INSERT INTO incident_attachments (incident_id, file_url, file_name) VALUES ($1, $2, $3)',
          [incidentId, attachment.url, attachment.name]
        );
      }
    }

    // Get organization notification email
    const orgResult = await pool.query(
      'SELECT notification_email FROM organizations WHERE id = $1',
      [organizationId]
    );

    if (orgResult.rows.length > 0) {
      const notificationEmail = orgResult.rows[0].notification_email;
      if (notificationEmail) {
        await sendEmail(
          notificationEmail,
          `New Incident Report: ${title}`,
          `<h2>New Incident Report</h2>
           <p><strong>Title:</strong> ${title}</p>
           <p><strong>Severity:</strong> ${severity}</p>
           <p><strong>Location:</strong> ${location}</p>
           <p><strong>Description:</strong> ${description}</p>`
        );
      }
    }

    res.status(201).json({ success: true, incident: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get incidents for organization
router.get('/organization/:orgId', verifyToken, async (req, res) => {
  try {
    const { orgId } = req.params;

    if (!canAccessOrganization(req, orgId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      `SELECT i.*, u.first_name, u.last_name 
       FROM incidents i 
       JOIN users u ON i.user_id = u.id 
       WHERE i.organization_id = $1 
       ORDER BY i.created_at DESC`,
      [orgId]
    );

    res.json({ success: true, incidents: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get incident details
router.get('/:id', verifyToken, async (req, res) => {
  try {
    const { id } = req.params;
    const result = await pool.query(
      `SELECT i.*, u.first_name, u.last_name 
       FROM incidents i 
       JOIN users u ON i.user_id = u.id 
       WHERE i.id = $1`,
      [id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Incident not found' });
    }

    if (!canAccessOrganization(req, result.rows[0].organization_id)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const attachments = await pool.query(
      'SELECT * FROM incident_attachments WHERE incident_id = $1',
      [id]
    );

    res.json({ success: true, incident: result.rows[0], attachments: attachments.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Update incident status
router.put('/:id', verifyToken, async (req, res) => {
  try {
    const { id } = req.params;
    const { status } = req.body;

    const existing = await pool.query('SELECT organization_id FROM incidents WHERE id = $1', [id]);
    if (existing.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Incident not found' });
    }

    if (!canAccessOrganization(req, existing.rows[0].organization_id)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      'UPDATE incidents SET status = $1 WHERE id = $2 RETURNING *',
      [status, id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Incident not found' });
    }

    res.json({ success: true, incident: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

module.exports = router;
