import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config/app_config.dart';
import '../models/models.dart';

class ChecklistService {
  final String token;

  ChecklistService({required this.token});

  Map<String, String> _getHeaders() {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<List<Checklist>> getChecklists(int organizationId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.checklistsEndpoint}/organization/$organizationId',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final checklists = (data['checklists'] as List)
            .map((json) => Checklist.fromJson(json))
            .toList();
        return checklists;
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> getChecklistDetails(String checklistId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.checklistsEndpoint}/$checklistId',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>> createChecklist({
    required String title,
    required String description,
    required int organizationId,
    required String checklistType,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}${ApiConfig.checklistsEndpoint}'),
            headers: _getHeaders(),
            body: jsonEncode({
              'title': title,
              'description': description,
              'organizationId': organizationId,
              'checklistType': checklistType,
              'items': <String>[],
            }),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 201 && data['success'] == true,
        'message': data['message'] ??
            (response.statusCode == 201
                ? 'Checklist created'
                : 'Failed to create checklist'),
      };
    } catch (_) {
      return {'success': false, 'message': 'Failed to create checklist'};
    }
  }

  Future<Map<String, dynamic>> updateChecklist({
    required String checklistId,
    required String title,
    required String description,
    required String checklistType,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse(
                '${ApiConfig.baseUrl}${ApiConfig.checklistsEndpoint}/$checklistId'),
            headers: _getHeaders(),
            body: jsonEncode({
              'title': title,
              'description': description,
              'checklistType': checklistType,
            }),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 200 && data['success'] == true,
        'message': data['message'] ??
            (response.statusCode == 200
                ? 'Checklist updated'
                : 'Failed to update checklist'),
      };
    } catch (_) {
      return {'success': false, 'message': 'Failed to update checklist'};
    }
  }

  Future<Map<String, dynamic>> deleteChecklist(String checklistId) async {
    try {
      final response = await http
          .delete(
            Uri.parse(
                '${ApiConfig.baseUrl}${ApiConfig.checklistsEndpoint}/$checklistId'),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 200 && data['success'] == true,
        'message': data['message'] ??
            (response.statusCode == 200
                ? 'Checklist deleted'
                : 'Failed to delete checklist'),
      };
    } catch (_) {
      return {'success': false, 'message': 'Failed to delete checklist'};
    }
  }

  Future<Map<String, dynamic>> addChecklistItem({
    required String checklistId,
    required String itemText,
    required int orderIndex,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse(
                '${ApiConfig.baseUrl}${ApiConfig.checklistsEndpoint}/$checklistId/items'),
            headers: _getHeaders(),
            body: jsonEncode({
              'itemText': itemText,
              'orderIndex': orderIndex,
            }),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 201 && data['success'] == true,
        'message': data['message'] ??
            (response.statusCode == 201
                ? 'Checklist item added'
                : 'Failed to add checklist item'),
      };
    } catch (_) {
      return {'success': false, 'message': 'Failed to add checklist item'};
    }
  }

  Future<Map<String, dynamic>> updateChecklistItem({
    required String checklistId,
    required int itemId,
    required String itemText,
    required int orderIndex,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.checklistsEndpoint}/$checklistId/items/$itemId',
            ),
            headers: _getHeaders(),
            body: jsonEncode({
              'itemText': itemText,
              'orderIndex': orderIndex,
            }),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 200 && data['success'] == true,
        'message': data['message'] ??
            (response.statusCode == 200
                ? 'Checklist item updated'
                : 'Failed to update checklist item'),
      };
    } catch (_) {
      return {'success': false, 'message': 'Failed to update checklist item'};
    }
  }

  Future<Map<String, dynamic>> deleteChecklistItem({
    required String checklistId,
    required int itemId,
  }) async {
    try {
      final response = await http
          .delete(
            Uri.parse(
              '${ApiConfig.baseUrl}${ApiConfig.checklistsEndpoint}/$checklistId/items/$itemId',
            ),
            headers: _getHeaders(),
          )
          .timeout(ApiConfig.timeout);

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 200 && data['success'] == true,
        'message': data['message'] ??
            (response.statusCode == 200
                ? 'Checklist item deleted'
                : 'Failed to delete checklist item'),
      };
    } catch (_) {
      return {'success': false, 'message': 'Failed to delete checklist item'};
    }
  }
}
