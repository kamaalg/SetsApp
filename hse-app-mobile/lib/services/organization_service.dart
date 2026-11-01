import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/models.dart';

class OrganizationService {
  final String token;

  OrganizationService({required this.token});

  Map<String, String> _getHeaders() {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<List<Organization>> getOrganizations() async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}${ApiConfig.organizationsEndpoint}'),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final organizations =
            (data['organizations'] as List<dynamic>? ?? const [])
                .whereType<Map>()
                .map((json) =>
                    Organization.fromJson(Map<String, dynamic>.from(json)))
                .toList();
        return organizations;
      }

      return [];
    } catch (_) {
      return [];
    }
  }
}
