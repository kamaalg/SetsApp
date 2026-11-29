const express = require('express');
const router = express.Router();
const pool = require('../config/database');
const {
  verifyToken,
  isAdminOrOrgAdmin,
  canAccessOrganization,
} = require('../middleware/auth');
const setsConfig = require('../config/sets');
const setsClient = require('../services/setsClient');

// Fetch SETS analytics (spec API 2) for the dashboard. Returns null when SETS
// isn't live so the local analytics keep working (hybrid mode).
async function getSetsAnalytics(orgId, query) {
  if (!setsConfig.enabled || !setsConfig.baseUrl) return null;
  const now = new Date();
  const from = query.from_utc || new Date(now.getTime() - 30 * 86400000).toISOString();
  const to = query.to_utc || now.toISOString();
  const result = await setsClient.fetchAnalytics({
    from_utc: from,
    to_utc: to,
    organization_id: String(orgId),
    site_id: query.site_id,
    template_code: query.template_code,
    group_by: query.group_by || 'day',
    page_size: query.page_size,
    cursor: query.cursor,
  });
  return result.ok
    ? { source: 'sets', ...result.body }
    : { source: 'sets', error: result.error || 'unavailable' };
}

// Get organization analytics
router.get('/organization/:orgId', verifyToken, isAdminOrOrgAdmin, async (req, res) => {
  try {
    const { orgId } = req.params;

    if (!canAccessOrganization(req, orgId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    // Total incidents
    const incidentsResult = await pool.query(
      'SELECT COUNT(*) as total, status FROM incidents WHERE organization_id = $1 GROUP BY status',
      [orgId]
    );

    // Total audits
    const auditsResult = await pool.query(
      'SELECT COUNT(*) as total FROM audit_reports WHERE organization_id = $1',
      [orgId]
    );

    // Incidents by severity
    const severityResult = await pool.query(
      'SELECT severity, COUNT(*) as count FROM incidents WHERE organization_id = $1 GROUP BY severity',
      [orgId]
    );

    // Audits by month
    const monthlyResult = await pool.query(
      `SELECT DATE_TRUNC('month', created_at) as month, COUNT(*) as count 
       FROM audit_reports 
       WHERE organization_id = $1 
       GROUP BY DATE_TRUNC('month', created_at)
       ORDER BY month DESC
       LIMIT 12`,
      [orgId]
    );

    // Incidents by location
    const locationResult = await pool.query(
      'SELECT location, COUNT(*) as count FROM incidents WHERE organization_id = $1 GROUP BY location ORDER BY count DESC LIMIT 10',
      [orgId]
    );

    // Audits by inspection type
    const auditTypeResult = await pool.query(
      'SELECT inspection_type, COUNT(*) as count FROM audit_reports WHERE organization_id = $1 AND inspection_type IS NOT NULL GROUP BY inspection_type ORDER BY count DESC',
      [orgId]
    );

    // Audits by location
    const auditLocationResult = await pool.query(
      'SELECT location, COUNT(*) as count FROM audit_reports WHERE organization_id = $1 AND location IS NOT NULL GROUP BY location ORDER BY count DESC LIMIT 10',
      [orgId]
    );

    // Audits by status
    const auditStatusResult = await pool.query(
      'SELECT status, COUNT(*) as count FROM audit_reports WHERE organization_id = $1 GROUP BY status',
      [orgId]
    );

    // Hybrid: local analytics always; SETS checklist metrics overlaid when live.
    const sets = await getSetsAnalytics(orgId, req.query);

    res.json({
      success: true,
      analytics: {
        incidentsByStatus: incidentsResult.rows,
        totalAudits: auditsResult.rows[0],
        incidentsBySeverity: severityResult.rows,
        auditsByMonth: monthlyResult.rows,
        incidentsByLocation: locationResult.rows,
        auditsByType: auditTypeResult.rows,
        auditsByLocation: auditLocationResult.rows,
        auditsByStatus: auditStatusResult.rows,
        setsChecklists: sets
      }
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

// Get dashboard data
router.get('/dashboard/:orgId', verifyToken, async (req, res) => {
  try {
    const { orgId } = req.params;

    if (!canAccessOrganization(req, orgId)) {
      return res.status(403).json({ success: false, message: 'Unauthorized for organization' });
    }

    // Recent incidents
    const recentIncidents = await pool.query(
      `SELECT id, title, severity, status, created_at FROM incidents 
       WHERE organization_id = $1 
       ORDER BY created_at DESC 
       LIMIT 5`,
      [orgId]
    );

    // Recent audits
    const recentAudits = await pool.query(
      `SELECT ar.id, ar.title, ar.created_at, u.first_name, u.last_name 
       FROM audit_reports ar
       JOIN users u ON ar.user_id = u.id
       WHERE ar.organization_id = $1
       ORDER BY ar.created_at DESC
       LIMIT 5`,
      [orgId]
    );

    res.json({
      success: true,
      dashboard: {
        recentIncidents: recentIncidents.rows,
        recentAudits: recentAudits.rows
      }
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

module.exports = router;
