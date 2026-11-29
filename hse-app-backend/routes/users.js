const express = require('express');
const router = express.Router();
const bcrypt = require('bcryptjs');
const pool = require('../config/database');
const {
  verifyToken,
  isAdminOrOrgAdmin,
  canAccessOrganization,
} = require('../middleware/auth');

// Get all users in organization
router.get('/organization/:orgId', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { orgId } = req.params;

    if (!canAccessOrganization(req, orgId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    const result = await pool.query(
      'SELECT id, email, first_name, last_name, role, created_at FROM users WHERE organization_id = $1',
      [orgId]
    );

    res.json({ success: true, users: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Create user (Admin or Org Admin)
router.post('/', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const {
      email,
      password,
      firstName,
      lastName,
      role = 'auditor',
      organizationId,
    } = req.body;

    if (!email || !password || !firstName || !lastName || !organizationId) {
      return res.status(400).json({
        success: false,
        message:
          'email, password, firstName, lastName, and organizationId are required',
      });
    }

    if (req.user.role === 'org_admin' && Number(req.user.organizationId) !== Number(organizationId)) {
      return res.status(403).json({ success: false, message: 'Organization admin can only manage own organization' });
    }

    let normalizedRole = 'auditor';
    if (role === 'admin' || role === 'org_admin' || role === 'auditor') {
      normalizedRole = role;
    }

    if (req.user.role === 'org_admin' && normalizedRole === 'admin') {
      return res.status(403).json({ success: false, message: 'Organization admin cannot assign global admin role' });
    }

    const userExists = await pool.query('SELECT id FROM users WHERE email = $1', [
      email,
    ]);

    if (userExists.rows.length > 0) {
      return res
        .status(400)
        .json({ success: false, message: 'User already exists with this email' });
    }

    const hashedPassword = await bcrypt.hash(password, 10);

    const result = await pool.query(
      `INSERT INTO users (email, password, first_name, last_name, role, organization_id)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING id, email, first_name, last_name, role, organization_id, created_at`,
      [
        email,
        hashedPassword,
        firstName,
        lastName,
        normalizedRole,
        organizationId,
      ]
    );

    res.status(201).json({ success: true, user: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get user profile
router.get('/profile', verifyToken, async (req, res) => {
  try {
    const result = await pool.query(
      'SELECT id, email, first_name, last_name, role, organization_id FROM users WHERE id = $1',
      [req.user.id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    res.json({ success: true, user: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Update user
router.put('/:id', verifyToken, async (req, res) => {
  try {
    const { id } = req.params;
    const { firstName, lastName, email, role, organizationId, password } = req.body;

    const isSelfUpdate = req.user.id === parseInt(id, 10);
    const isManager = req.user.role === 'admin' || req.user.role === 'org_admin';

    // User can only update their own profile unless admin/org_admin
    if (!isSelfUpdate && !isManager) {
      return res.status(403).json({ success: false, message: 'Unauthorized' });
    }

    const existingUser = await pool.query('SELECT * FROM users WHERE id = $1', [id]);

    if (existingUser.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    const targetUser = existingUser.rows[0];

    if (req.user.role === 'org_admin') {
      if (Number(targetUser.organization_id) !== Number(req.user.organizationId)) {
        return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
      }
      if (!isSelfUpdate && targetUser.role === 'admin') {
        return res.status(403).json({ success: false, message: 'Cannot manage global admin users' });
      }
    }

    const canManageUser = req.user.role === 'admin' || req.user.role === 'org_admin';

    // Non-managers can only edit own name
    const nextFirstName =
      canManageUser ? firstName ?? targetUser.first_name : firstName;
    const nextLastName =
      canManageUser ? lastName ?? targetUser.last_name : lastName;
    const nextEmail = canManageUser ? email ?? targetUser.email : targetUser.email;
    const nextRole =
      canManageUser
        ? role === 'admin' || role === 'org_admin' || role === 'auditor'
          ? role
          : 'auditor'
        : targetUser.role;
    const nextOrganizationId =
      req.user.role === 'admin'
        ? organizationId ?? targetUser.organization_id
        : req.user.role === 'org_admin'
          ? req.user.organizationId
        : targetUser.organization_id;

    if (req.user.role === 'org_admin' && nextRole === 'admin') {
      return res.status(403).json({ success: false, message: 'Organization admin cannot assign global admin role' });
    }

    if (!nextFirstName || !nextLastName) {
      return res
        .status(400)
        .json({ success: false, message: 'firstName and lastName are required' });
    }

    if (nextEmail !== targetUser.email) {
      const duplicate = await pool.query(
        'SELECT id FROM users WHERE email = $1 AND id <> $2',
        [nextEmail, id]
      );
      if (duplicate.rows.length > 0) {
        return res
          .status(400)
          .json({ success: false, message: 'Email is already in use' });
      }
    }

    let passwordToPersist = targetUser.password;
    if (canManageUser && password && password.trim().length > 0) {
      passwordToPersist = await bcrypt.hash(password.trim(), 10);
    }

    const result = await pool.query(
      `UPDATE users
       SET first_name = $1,
           last_name = $2,
           email = $3,
           role = $4,
           organization_id = $5,
           password = $6
       WHERE id = $7
       RETURNING id, email, first_name, last_name, role, organization_id, created_at`,
      [
        nextFirstName,
        nextLastName,
        nextEmail,
        nextRole,
        nextOrganizationId,
        passwordToPersist,
        id,
      ]
    );


    res.json({ success: true, user: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Delete user (Admin or Org Admin)
router.delete('/:id', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { id } = req.params;

    if (req.user.id === parseInt(id, 10)) {
      return res
        .status(400)
        .json({ success: false, message: 'You cannot delete your own account' });
    }

    const existingUser = await pool.query('SELECT id, organization_id, role FROM users WHERE id = $1', [id]);
    if (existingUser.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    const targetUser = existingUser.rows[0];

    // Prevent deletion of any admin user in all cases
    if (targetUser.role === 'admin') {
      return res.status(403).json({ success: false, message: 'Admin users cannot be deleted' });
    }

    if (req.user.role === 'org_admin') {
      if (Number(targetUser.organization_id) !== Number(req.user.organizationId)) {
        return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
      }
    }

    // Delete dependent records first
    // Delete audit_responses for audits created by this user
    await pool.query(
      `DELETE FROM audit_responses
       WHERE audit_id IN (
         SELECT id FROM audit_reports WHERE user_id = $1
       )`,
      [id]
    );
    // Delete audit_actions for audits created by this user
    await pool.query(
      `DELETE FROM audit_actions
       WHERE audit_id IN (
         SELECT id FROM audit_reports WHERE user_id = $1
       )`,
      [id]
    );
    // Delete audit reports created by this user
    await pool.query('DELETE FROM audit_reports WHERE user_id = $1', [id]);
    // Delete incidents created by this user
    await pool.query('DELETE FROM incidents WHERE user_id = $1', [id]);
    // Delete the user
    const result = await pool.query(
      'DELETE FROM users WHERE id = $1 RETURNING id, email',
      [id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    res.json({ success: true, deletedUser: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

module.exports = router;
