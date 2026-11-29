# HSE App Backend

REST API backend for the HSE (Health, Safety, Environment) Application.

## Features
- User authentication & authorization
- Organization management
- Incident reporting with attachments
- Audit reporting with customizable checklists
- Analytics and dashboard
- Email notifications
- Role-based access control

## Setup

1. Install dependencies:
\`\`\`bash
npm install
\`\`\`

2. Create `.env` file from `.env.example`:
\`\`\`bash
cp .env.example .env
\`\`\`

3. Update `.env` with your configuration (database, email, etc.)

4. Run database migrations:
\`\`\`bash
npm run migrate
\`\`\`

5. Start the server:
\`\`\`bash
npm run dev
\`\`\`

## API Endpoints

### Auth
- POST `/api/auth/register` - Register new user
- POST `/api/auth/login` - Login user
- POST `/api/auth/verify` - Verify token

### Users
- GET `/api/users/profile` - Get current user profile
- PUT `/api/users/:id` - Update user
- GET `/api/users/organization/:orgId` - Get org users

### Organizations
- GET `/api/organizations` - Get all organizations
- POST `/api/organizations` - Create organization (Admin)
- GET `/api/organizations/:id` - Get organization details
- PUT `/api/organizations/:id` - Update organization (Admin)

### Incidents
- POST `/api/incidents` - Create incident
- GET `/api/incidents/organization/:orgId` - Get org incidents
- GET `/api/incidents/:id` - Get incident details
- PUT `/api/incidents/:id` - Update incident status

### Audits
- POST `/api/audits` - Create audit report
- GET `/api/audits/organization/:orgId` - Get org audits
- GET `/api/audits/:id` - Get audit details

### Checklists
- GET `/api/checklists/organization/:orgId` - Get org checklists
- POST `/api/checklists` - Create checklist (Admin)
- GET `/api/checklists/:id` - Get checklist with items
- PUT `/api/checklists/:id` - Update checklist (Admin)

### Analytics
- GET `/api/analytics/organization/:orgId` - Get organization analytics
- GET `/api/analytics/dashboard/:orgId` - Get dashboard data
