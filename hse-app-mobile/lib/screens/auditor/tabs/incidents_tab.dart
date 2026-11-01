import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/models.dart';
import '../../../services/incident_service.dart';
import '../../../providers/auth_provider.dart';
import '../../../config/app_theme.dart';
import 'create_incident_screen.dart';

class IncidentsTab extends StatefulWidget {
  const IncidentsTab({Key? key}) : super(key: key);

  @override
  State<IncidentsTab> createState() => _IncidentsTabState();
}

class _IncidentsTabState extends State<IncidentsTab> {
  late IncidentService _incidentService;
  late Future<List<Incident>> _incidentsFuture;

  @override
  void initState() {
    super.initState();
    _setupIncidentService();
  }

  void _setupIncidentService() {
    final authProvider = context.read<AuthProvider>();
    _incidentService = IncidentService(token: authProvider.token!);
    _incidentsFuture =
        _incidentService.getIncidents(authProvider.organizationId!);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _setupIncidentService();
        });
      },
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Incident Reports',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Report New Incident'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const CreateIncidentScreen(),
                  ),
                ).then((_) {
                  setState(() {
                    _setupIncidentService();
                  });
                });
              },
            ),
            const SizedBox(height: 24),
            Expanded(
              child: FutureBuilder<List<Incident>>(
                future: _incidentsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return const Center(
                      child: Text('No incidents reported yet'),
                    );
                  }

                  final incidents = snapshot.data!;
                  return ListView.builder(
                    itemCount: incidents.length,
                    itemBuilder: (context, index) {
                      final incident = incidents[index];
                      return IncidentCard(incident: incident);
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

class IncidentCard extends StatelessWidget {
  final Incident incident;

  const IncidentCard({Key? key, required this.incident}) : super(key: key);

  Color _getSeverityColor(String severity) {
    switch (severity) {
      case 'low':
        return AppTheme.lowSeverity;
      case 'medium':
        return AppTheme.mediumSeverity;
      case 'high':
        return AppTheme.highSeverity;
      case 'critical':
        return AppTheme.criticalSeverity;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    incident.title,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getSeverityColor(incident.severity),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    incident.severity.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              incident.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Location: ${incident.location}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Chip(
                  label: Text(
                    incident.status.replaceAll('_', ' ').toUpperCase(),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
