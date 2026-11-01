import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/models.dart';

class UserService {
  final String token;

  UserService({required this.token});

  Map<String, String> _getHeaders() {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<List<User>> getOrganizationUsers(int organizationId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.usersEndpoint}/organization/$organizationId',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final users = (data['users'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((json) => User.fromJson(Map<String, dynamic>.from(json)))
            .toList();
        return users;
      }

      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> createUser({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String role,
    required int organizationId,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}${ApiConfig.usersEndpoint}'),
            headers: _getHeaders(),
            body: jsonEncode({
              'email': email,
              'password': password,
              'firstName': firstName,
              'lastName': lastName,
              'role': role,
              'organizationId': organizationId,
            }),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 201 && data['success'] == true,
        'message': data['message'] ??
            (response.statusCode == 201
                ? 'User created'
                : 'Failed to create user'),
      };
    } catch (_) {
      return {'success': false, 'message': 'Failed to create user'};
    }
  }

  Future<Map<String, dynamic>> updateUser({
    required int userId,
    required String email,
    required String firstName,
    required String lastName,
    required String role,
    required int organizationId,
    String? password,
  }) async {
    try {
      final payload = <String, dynamic>{
        'email': email,
        'firstName': firstName,
        'lastName': lastName,
        'role': role,
        'organizationId': organizationId,
      };
      if (password != null && password.trim().isNotEmpty) {
        payload['password'] = password.trim();
      }

      final response = await http
          .put(
            Uri.parse('${ApiConfig.baseUrl}${ApiConfig.usersEndpoint}/$userId'),
            headers: _getHeaders(),
            body: jsonEncode(payload),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 200 && data['success'] == true,
        'message': data['message'] ??
            (response.statusCode == 200
                ? 'User updated'
                : 'Failed to update user'),
      };
    } catch (_) {
      return {'success': false, 'message': 'Failed to update user'};
    }
  }

  Future<Map<String, dynamic>> deleteUser(int userId) async {
    try {
      final response = await http
          .delete(
            Uri.parse('${ApiConfig.baseUrl}${ApiConfig.usersEndpoint}/$userId'),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 200 && data['success'] == true,
        'message': data['message'] ??
            (response.statusCode == 200
                ? 'User deleted'
                : 'Failed to delete user'),
      };
    } catch (_) {
      return {'success': false, 'message': 'Failed to delete user'};
    }
  }
}
