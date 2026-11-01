import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/models.dart';
import '../../../services/audit_service.dart';
import '../../../providers/auth_provider.dart';

class AuditsMonitoringTab extends StatefulWidget {
  const AuditsMonitoringTab({Key? key}) : super(key: key);

  @override
  State<AuditsMonitoringTab> createState() => _AuditsMonitoringTabState();
}

class _AuditsMonitoringTabState extends State<AuditsMonitoringTab> {
  late AuditService _auditService;
  late Future<List<AuditReport>> _auditsFuture;

  @override
  void initState() {
    super.initState();
    _setupAuditService();
  }

  void _setupAuditService() {
    final authProvider = context.read<AuthProvider>();
    _auditService = AuditService(token: authProvider.token!);
    _auditsFuture = _auditService.getAudits(authProvider.organizationId!);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _setupAuditService();
        });
      },
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Audit Monitoring',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 24),
            Expanded(
              child: FutureBuilder<List<AuditReport>>(
                future: _auditsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return const Center(child: Text('No audit reports found'));
                  }

                  final audits = snapshot.data!;
                  return ListView.builder(
                    itemCount: audits.length,
                    itemBuilder: (context, index) {
                      final audit = audits[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ExpansionTile(
                          title: Text(audit.title),
                          subtitle: Text('By: ${audit.userFullName}'),
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    audit.description,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 16),
                                  if (audit.location != null &&
                                      audit.location!.isNotEmpty)
                                    Text(
                                      'Location: ${audit.location}',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  if (audit.inspectionType != null &&
                                      audit.inspectionType!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        'Type: ${audit.inspectionType}',
                                        style:
                                            Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ),
                                  if (audit.inspectionDate != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        'Inspection Date: ${audit.inspectionDate!.day}/${audit.inspectionDate!.month}/${audit.inspectionDate!.year}',
                                        style:
                                            Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Checklist: ${audit.checklistTitle ?? 'N/A'}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Created: ${audit.createdAt.day}/${audit.createdAt.month}/${audit.createdAt.year}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
