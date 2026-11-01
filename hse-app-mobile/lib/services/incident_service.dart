import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config/app_config.dart';
import '../models/models.dart';

class IncidentService {
  final String token;

  IncidentService({required this.token});

  Map<String, String> _getHeaders() {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> createIncident({
    required String title,
    required String description,
    required String severity,
    required String location,
    required int organizationId,
    List<Map<String, dynamic>>? attachments,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}${ApiConfig.incidentsEndpoint}'),
            headers: _getHeaders(),
            body: jsonEncode({
              'title': title,
              'description': description,
              'severity': severity,
              'location': location,
              'organizationId': organizationId,
              'attachments': attachments ?? [],
            }),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 201) {
        return jsonDecode(response.body);
      }
      return {'success': false, 'message': 'Failed to create incident'};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<List<Incident>> getIncidents(int organizationId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.incidentsEndpoint}/organization/$organizationId',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final incidents = (data['incidents'] as List)
            .map((json) => Incident.fromJson(json))
            .toList();
        return incidents;
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<Incident?> getIncidentDetails(String incidentId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.incidentsEndpoint}/$incidentId',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return Incident.fromJson(data['incident']);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<bool> updateIncidentStatus(String incidentId, String status) async {
    try {
      final response = await http
          .put(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.incidentsEndpoint}/$incidentId',
            ),
            headers: _getHeaders(),
            body: jsonEncode({'status': status}),
          )
          .timeout(ApiConfig.timeout);

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
