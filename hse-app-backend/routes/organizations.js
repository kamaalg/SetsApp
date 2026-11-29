const express = require('express');
const router = express.Router();
const pool = require('../config/database');
const { verifyToken, isAdmin, canAccessOrganization } = require('../middleware/auth');

// Get all organizations
router.get('/', verifyToken, async (req, res) => {
  try {
    let result;
    if (req.user.role === 'admin') {
      result = await pool.query('SELECT * FROM organizations ORDER BY name');
    } else {
      result = await pool.query('SELECT * FROM organizations WHERE id = $1 ORDER BY name', [
        req.user.organizationId,
      ]);
    }
    res.json({ success: true, organizations: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get organization by ID
router.get('/:id', verifyToken, async (req, res) => {
  try {
    const { id } = req.params;

    if (!canAccessOrganization(req, id)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query('SELECT * FROM organizations WHERE id = $1', [id]);

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Organization not found' });
    }

    res.json({ success: true, organization: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Create organization (Admin only)
router.post('/', verifyToken, isAdmin, async (req, res) => {
  try {
    const { name, description, notificationEmail } = req.body;

    const result = await pool.query(
      'INSERT INTO organizations (name, description, notification_email) VALUES ($1, $2, $3) RETURNING *',
      [name, description, notificationEmail]
    );

    res.status(201).json({ success: true, organization: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Update organization (Admin only)
router.put('/:id', verifyToken, isAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const { name, description, notificationEmail } = req.body;

    const result = await pool.query(
      'UPDATE organizations SET name = $1, description = $2, notification_email = $3 WHERE id = $4 RETURNING *',
      [name, description, notificationEmail, id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'Organization not found' });
    }

    res.json({ success: true, organization: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

module.exports = router;
