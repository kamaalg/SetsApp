# HSE App - Mobile Application

Complete Flutter-based HSE (Health, Safety, Environment) application for incident reporting and audit management.

## Features

### User (Auditor) Features
- **Sign-In/Registration**: Secure authentication
- **Report Incidents**: Create and track incident reports with:
  - Severity levels (Low, Medium, High, Critical)
  - Location information
  - Photo attachments
  - Detailed descriptions
- **Create Audit Reports**: Generate audit reports using:
  - Customizable checklists
  - Yes/No/N/A responses
  - Notes for each item
- **View Reports**: Track all submitted incidents and audits
- **Profile Management**: Manage user profile

### Admin Panel Features (Role-Based Access)
- **Dashboard**: 
  - Summary metrics
  - Recent incidents and audits
  - Quick overview of organization status
- **Incident Monitoring**:
  - View all incidents across organization
  - Filter by status (Open, In Progress, Resolved, Closed)
  - Update incident status
  - View detailed incident information
- **Audit Monitoring**:
  - View all audit reports
  - Track completion by auditors
  - View audit details and checklist responses
- **Organization Settings**:
  - Manage organization users
  - Configure checklists
  - Set notification preferences

## Installation

1. Ensure Flutter is installed:
```bash
flutter --version
```

2. Install dependencies:
```bash
flutter pub get
```

3. Run the app:
```bash
flutter run
```

## Project Structure

```
lib/
├── main.dart                 # App entry point
├── config/
│   ├── app_config.dart      # API configuration
│   └── app_theme.dart       # Theme and colors
├── models/
│   └── models.dart          # Data models
├── providers/
│   └── auth_provider.dart   # Authentication provider
├── services/
│   ├── auth_service.dart
│   ├── incident_service.dart
│   ├── audit_service.dart
│   ├── checklist_service.dart
│   └── analytics_service.dart
└── screens/
    ├── auth/
    │   └── login_screen.dart
    ├── auditor/
    │   ├── auditor_home_screen.dart
    │   └── tabs/
    │       ├── incidents_tab.dart
    │       ├── audits_tab.dart
    │       ├── profile_tab.dart
    │       ├── create_incident_screen.dart
    │       └── create_audit_screen.dart
    └── admin/
        ├── admin_home_screen.dart
        └── tabs/
            ├── dashboard_tab.dart
            ├── incidents_monitoring_tab.dart
            ├── audits_monitoring_tab.dart
            └── organization_settings_tab.dart
```

## How It Works

### Role-Based Access
The app automatically routes users based on their role:
- **Admin**: Gets access to admin dashboard with monitoring capabilities
- **Auditor**: Gets access to incident and audit creation features

### Authentication
1. User logs in with credentials
2. Backend validates and returns JWT token
3. Token is stored locally for future requests
4. Auto-login on app restart (if token is valid)

### API Communication
- All API requests include Bearer token in Authorization header
- Timeout set to 30 seconds for all requests
- Error handling for network failures

## Configuration

Update `lib/config/app_config.dart` with your backend URL:

```dart
static const String baseUrl = 'http://your-api-url:5000/api';
```

## Dependencies

- **provider**: State management
- **http**: HTTP requests
- **image_picker**: Image selection
- **shared_preferences**: Local storage
- **fl_chart**: Analytics charts
- **jwt_decoder**: JWT token decoding

## Notes

- Admin panel is integrated within the same app
- Different UI layouts based on user role
- Offline-first approach with local caching capability
- Image uploads are handled through Cloudinary or similar service
