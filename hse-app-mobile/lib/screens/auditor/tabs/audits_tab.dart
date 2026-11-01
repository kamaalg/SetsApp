import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/models.dart';
import '../../../services/audit_service.dart';
import '../../../providers/auth_provider.dart';
import 'create_audit_screen.dart';
import 'inspection_checks_screen.dart';

class AuditsTab extends StatefulWidget {
  const AuditsTab({Key? key}) : super(key: key);

  @override
  State<AuditsTab> createState() => _AuditsTabState();
}

class _AuditsTabState extends State<AuditsTab> {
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
              'Inspections',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Create New Inspection'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const CreateAuditScreen(),
                  ),
                ).then((_) {
                  setState(() {
                    _setupAuditService();
                  });
                });
              },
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
                    return const Center(child: Text('No audit reports yet'));
                  }

                  final audits = snapshot.data!;
                  return ListView.builder(
                    itemCount: audits.length,
                    itemBuilder: (context, index) {
                      final audit = audits[index];
                      return AuditCard(
                        audit: audit,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  InspectionChecksScreen(inspection: audit),
                            ),
                          ).then((_) {
                            setState(() {
                              _setupAuditService();
                            });
                          });
                        },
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

class AuditCard extends StatelessWidget {
  final AuditReport audit;
  final VoidCallback onTap;

  const AuditCard({
    Key? key,
    required this.audit,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                audit.title,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Text(
                audit.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  if (audit.location != null && audit.location!.isNotEmpty)
                    Text(
                      'Location: ${audit.location}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (audit.inspectionType != null &&
                      audit.inspectionType!.isNotEmpty)
                    Text(
                      'Type: ${audit.inspectionType}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (audit.inspectionDate != null)
                    Text(
                      'Date: ${audit.inspectionDate!.day}/${audit.inspectionDate!.month}/${audit.inspectionDate!.year}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      audit.checklistTitle ?? 'N/A',
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    children: [
                      Text(
                        '${audit.createdAt.day}/${audit.createdAt.month}/${audit.createdAt.year}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right, size: 18),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onTap,
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Open Checks'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
