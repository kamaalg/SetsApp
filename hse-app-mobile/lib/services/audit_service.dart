import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config/app_config.dart';
import '../models/models.dart';

class AuditService {
  final String token;

  AuditService({required this.token});

  Map<String, String> _getHeaders() {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> createAudit({
    required String title,
    required String description,
    String? checklistId,
    required int organizationId,
    required String inspectionDate,
    required String location,
    required String inspectionType,
    required Map<String, dynamic> additionalData,
    List<Map<String, dynamic>> responses = const [],
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}${ApiConfig.auditsEndpoint}'),
            headers: _getHeaders(),
            body: jsonEncode({
              'title': title,
              'description': description,
              'checklistId': checklistId,
              'organizationId': organizationId,
              'inspectionDate': inspectionDate,
              'location': location,
              'inspectionType': inspectionType,
              'additionalData': additionalData,
              'responses': responses,
            }),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 201) {
        return jsonDecode(response.body);
      }
      return {'success': false, 'message': 'Failed to create audit'};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> getInspectionChecks(String inspectionId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.auditsEndpoint}/$inspectionId/checks',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final sections = (data['sections'] as List<dynamic>)
            .map((json) => ChecklistSection.fromJson(json))
            .toList();
        final inspection = AuditReport.fromJson(data['inspection']);
        return {
          'success': true,
          'inspection': inspection,
          'sections': sections,
        };
      }

      return {'success': false, 'message': 'Failed to load checks'};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> submitCheckResponse({
    required String inspectionId,
    required int checkItemId,
    required String response,
    String? notes,
    Map<String, dynamic>? action,
  }) async {
    try {
      final payload = {
        'response': response,
        'notes': notes,
        'action': action,
      };

      final apiResponse = await http
          .post(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.auditsEndpoint}/$inspectionId/checks/$checkItemId/response',
            ),
            headers: _getHeaders(),
            body: jsonEncode(payload),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(apiResponse.body);
      if (apiResponse.statusCode == 200) {
        return data;
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Failed to save check response',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> completeInspection(String inspectionId) async {
    try {
      final response = await http
          .post(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.auditsEndpoint}/$inspectionId/complete',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return data;
      }

      return {
        'success': false,
        'message': data['message'] ?? 'Failed to complete inspection',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<List<AuditReport>> getAudits(int organizationId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.auditsEndpoint}/organization/$organizationId',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final audits = (data['audits'] as List)
            .map((json) => AuditReport.fromJson(json))
            .toList();
        return audits;
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<AuditReport?> getAuditDetails(String auditId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.auditsEndpoint}/$auditId',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return AuditReport.fromJson(data['audit']);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<InspectionOptions?> getInspectionOptions(int organizationId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.auditsEndpoint}/options/$organizationId',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['options'] != null) {
          return InspectionOptions.fromJson(data['options']);
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}
