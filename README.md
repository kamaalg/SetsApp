# HSE Application - Complete Setup Guide

## Project Structure

```
HSE_app/
├── hse-app-backend/          # Node.js REST API
│   ├── config/               # Configuration files
│   ├── middleware/           # Authentication middleware
│   ├── routes/               # API endpoints
│   ├── services/             # Business logic
│   ├── database/             # Database schema
│   ├── scripts/              # Migration scripts
│   ├── server.js             # Main server file
│   └── package.json
│
├── hse-app-mobile/           # Flutter Application
│   ├── lib/
│   │   ├── main.dart         # App entry point
│   │   ├── config/           # App configuration
│   │   ├── models/           # Data models
│   │   ├── providers/        # State management
│   │   ├── services/         # API services
│   │   └── screens/          # UI screens
│   └── pubspec.yaml
│
└── README.md                 # This file
```

## Backend Setup

### Prerequisites
- Node.js 16+
- PostgreSQL 12+
- npm

### Installation

1. Navigate to backend directory:
```bash
cd hse-app-backend
```

2. Install dependencies:
```bash
npm install
```

3. Create `.env` file from `.env.example`:
```bash
cp .env.example .env
```

4. Configure database connection in `.env`:
```
DB_HOST=localhost
DB_PORT=5432
DB_NAME=hse_app
DB_USER=postgres
DB_PASSWORD=your_password
```

5. Create PostgreSQL database:
```bash
createdb hse_app
```

6. Run migrations:
```bash
npm run migrate
```

7. Start the server:
```bash
npm run dev
```

Server will run on `http://localhost:5000`

## Mobile App Setup

### Prerequisites
- Flutter SDK 3.0+
- Android SDK or Xcode (for iOS)
- An emulator or physical device

### Installation

1. Navigate to mobile directory:
```bash
cd hse-app-mobile
```

2. Get dependencies:
```bash
flutter pub get
```

3. Update API endpoint in `lib/config/app_config.dart`:
```dart
static const String baseUrl = 'http://your-api-url:5000/api';
```

4. Run the app:
```bash
flutter run
```

## Database Schema

The backend automatically creates these tables:

- **organizations**: Organization data with notification settings
- **users**: User accounts with roles (admin/auditor)
- **incidents**: Incident reports with severity levels
- **incident_attachments**: Photos/files for incidents
- **checklists**: Audit checklists by organization
- **checklist_items**: Individual checklist items
- **audit_reports**: Completed audit reports
- **audit_responses**: Responses to checklist items

## API Endpoints

### Authentication
- `POST /api/auth/register` - Register new user
- `POST /api/auth/login` - Login user
- `POST /api/auth/verify` - Verify token

### Users
- `GET /api/users/profile` - Get current user
- `GET /api/users/organization/:orgId` - Get org users

### Incidents
- `POST /api/incidents` - Create incident
- `GET /api/incidents/organization/:orgId` - Get org incidents
- `GET /api/incidents/:id` - Get incident details
- `PUT /api/incidents/:id` - Update incident status

### Audits
- `POST /api/audits` - Create audit
- `GET /api/audits/organization/:orgId` - Get org audits
- `GET /api/audits/:id` - Get audit details

### Checklists
- `GET /api/checklists/organization/:orgId` - Get org checklists
- `POST /api/checklists` - Create checklist
- `GET /api/checklists/:id` - Get checklist with items

### Analytics
- `GET /api/analytics/organization/:orgId` - Get organization analytics
- `GET /api/analytics/dashboard/:orgId` - Get dashboard data

## User Roles

### Admin
- Access to admin panel/dashboard
- Monitor all incidents and audits
- Create and manage checklists
- Manage organization users
- View analytics and reports
- Update incident status

### Auditor
- Create incident reports
- Upload photos/attachments
- Create audit reports
- View their own reports
- Access organizational checklists

## Key Features

### Incident Reporting
- Title, description, severity level, location
- Photo attachments (multiple images)
- Status tracking (Open, In Progress, Resolved, Closed)
- Automatic email notifications to organization

### Audit Reports
- Based on customizable checklists
- Yes/No/N/A responses
- Notes for each item
- Track audit completion

### Admin Dashboard
- Quick metrics overview
- Recent incidents and audits
- Filter and search capabilities
- Status update management

### Email Notifications
- New incident alerts
- Customizable recipient per organization
- Automatic sending via SMTP

## Email Configuration

Update `.env` with your SMTP settings:
```
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=your_email@gmail.com
SMTP_PASS=your_app_password
```

For Gmail, use [App Password](https://support.google.com/accounts/answer/185833)

## File Upload

Images are prepared for upload to cloud storage. Configure Cloudinary:
```
CLOUDINARY_NAME=your_cloudinary_name
CLOUDINARY_API_KEY=your_api_key
CLOUDINARY_API_SECRET=your_api_secret
```

## Development Tips

### Backend
- Use `npm run dev` for development with auto-reload
- Check logs in console for debugging
- Test endpoints with Postman or similar

### Mobile
- Use `flutter run -v` for verbose logging
- Hot reload during development: `r` in terminal
- Hot restart: `R` in terminal

## Deployment

### Backend
- Deploy to Heroku, AWS, or similar
- Use production database
- Set environment variables securely
- Enable HTTPS

### Mobile
- Build APK: `flutter build apk`
- Build iOS: `flutter build ios`
- Upload to app stores

## Troubleshooting

### Connection Issues
- Ensure backend is running and accessible
- Check `baseUrl` in app config
- Verify firewall settings

### Database Issues
- Check PostgreSQL is running
- Verify connection string in `.env`
- Run migrations again if needed

### Authentication Issues
- Ensure JWT_SECRET is set in `.env`
- Check token expiry time
- Verify token is included in API requests

## Support

For issues or questions, refer to:
- Flutter documentation: https://flutter.dev/docs
- Express.js documentation: https://expressjs.com/
- PostgreSQL documentation: https://www.postgresql.org/docs/
