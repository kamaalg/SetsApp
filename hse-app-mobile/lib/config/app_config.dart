class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3001/api',
  );
  static const String authEndpoint = '/auth';
  static const String usersEndpoint = '/users';
  static const String organizationsEndpoint = '/organizations';
  static const String incidentsEndpoint = '/incidents';
  static const String auditsEndpoint = '/audits';
  static const String checklistsEndpoint = '/checklists';
  static const String analyticsEndpoint = '/analytics';

  static const Duration timeout = Duration(seconds: 30);
}

class StorageKeys {
  static const String token = 'auth_token';
  static const String userId = 'user_id';
  static const String userRole = 'user_role';
  static const String userEmail = 'user_email';
  static const String userName = 'user_name';
  static const String organizationId = 'organization_id';
}
