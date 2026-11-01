import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import '../services/auth_service.dart';
import '../config/app_config.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  bool _isAuthenticated = false;
  bool _isInitialized = false;
  String? _userRole;
  int? _userId;
  String? _userEmail;
  String? _userName;
  int? _organizationId;
  String? _token;

  // Getters
  bool get isAuthenticated => _isAuthenticated;
  bool get isInitialized => _isInitialized;
  String? get userRole => _userRole;
  int? get userId => _userId;
  String? get userEmail => _userEmail;
  String? get userName => _userName;
  int? get organizationId => _organizationId;
  String? get token => _token;
  bool get isAdmin => _userRole == 'admin';
  bool get isOrgAdmin => _userRole == 'org_admin';
  bool get isAdminPanelUser => _userRole == 'admin' || _userRole == 'org_admin';
  bool get isAuditor => _userRole == 'auditor';

  // Check authentication status
  Future<void> checkAuthStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(StorageKeys.token);

      if (token != null && !JwtDecoder.isExpired(token)) {
        _token = token;
        _isAuthenticated = true;
        _userRole = prefs.getString(StorageKeys.userRole);
        _userId = prefs.getInt(StorageKeys.userId);
        _userEmail = prefs.getString(StorageKeys.userEmail);
        _userName = prefs.getString(StorageKeys.userName);
        _organizationId = prefs.getInt(StorageKeys.organizationId);
      } else {
        await logout();
      }
    } catch (e) {
      debugPrint('Error checking auth status: $e');
    }
    _isInitialized = true;
    notifyListeners();
  }

  // Login
  Future<bool> login(String email, String password) async {
    try {
      final response = await _authService.login(email, password);

      if (response['success'] == true) {
        final token = response['token'];
        final user = response['user'];

        _token = token;
        _isAuthenticated = true;
        _userRole = user['role'] ?? 'auditor';
        _userId = user['id'];
        _userEmail = user['email'];
        _userName = '${user['firstName']} ${user['lastName']}';
        _organizationId = user['organizationId'];

        // Save to local storage
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(StorageKeys.token, token);
        await prefs.setString(StorageKeys.userRole, _userRole!);
        await prefs.setInt(StorageKeys.userId, _userId!);
        await prefs.setString(StorageKeys.userEmail, _userEmail!);
        await prefs.setString(StorageKeys.userName, _userName!);
        await prefs.setInt(StorageKeys.organizationId, _organizationId!);

        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Login error: $e');
      return false;
    }
  }

  // Register
  Future<bool> register(
    String email,
    String password,
    String firstName,
    String lastName,
    int organizationId,
  ) async {
    try {
      final response = await _authService.register(
        email,
        password,
        firstName,
        lastName,
        organizationId,
      );

      if (response['success'] == true) {
        final token = response['token'];
        final user = response['user'];

        _token = token;
        _isAuthenticated = true;
        _userRole = user['role'] ?? 'auditor';
        _userId = user['id'];
        _userEmail = user['email'];
        _userName = '$firstName $lastName';
        _organizationId = user['organization_id'];

        // Save to local storage
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(StorageKeys.token, token);
        await prefs.setString(StorageKeys.userRole, _userRole!);
        await prefs.setInt(StorageKeys.userId, _userId!);
        await prefs.setString(StorageKeys.userEmail, _userEmail!);
        await prefs.setString(StorageKeys.userName, _userName!);
        await prefs.setInt(StorageKeys.organizationId, _organizationId!);

        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Register error: $e');
      return false;
    }
  }

  // Logout
  Future<void> logout() async {
    _isAuthenticated = false;
    _userRole = null;
    _userId = null;
    _userEmail = null;
    _userName = null;
    _organizationId = null;
    _token = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    notifyListeners();
  }
}
