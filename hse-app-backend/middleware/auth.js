const jwt = require('jsonwebtoken');

const verifyToken = (req, res, next) => {
  const token = req.headers.authorization?.split(' ')[1];

  if (!token) {
    return res.status(401).json({ success: false, message: 'No token provided' });
  }

  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    req.user = decoded;
    next();
  } catch (error) {
    return res.status(401).json({ success: false, message: 'Invalid token' });
  }
};

const isAdmin = (req, res, next) => {
  if (req.user.role !== 'admin') {
    return res.status(403).json({ success: false, message: 'Admin access required' });
  }
  next();
};

const isAdminOrOrgAdmin = (req, res, next) => {
  if (req.user.role !== 'admin' && req.user.role !== 'org_admin') {
    return res
      .status(403)
      .json({ success: false, message: 'Admin or organization admin access required' });
  }
  next();
};

const canAccessOrganization = (req, organizationId) => {
  if (req.user.role === 'admin') return true;
  if (req.user.role === 'org_admin') {
    return Number(req.user.organizationId) === Number(organizationId);
  }
  return Number(req.user.organizationId) === Number(organizationId);
};

const isAuditor = (req, res, next) => {
  if (req.user.role !== 'auditor' && req.user.role !== 'admin') {
    return res.status(403).json({ success: false, message: 'Auditor access required' });
  }
  next();
};

module.exports = { verifyToken, isAdmin, isAdminOrOrgAdmin, isAuditor, canAccessOrganization };
