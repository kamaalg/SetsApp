import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/models.dart';
import '../../../services/incident_service.dart';
import '../../../providers/auth_provider.dart';
import '../../../config/app_theme.dart';

class IncidentsMonitoringTab extends StatefulWidget {
  const IncidentsMonitoringTab({Key? key}) : super(key: key);

  @override
  State<IncidentsMonitoringTab> createState() => _IncidentsMonitoringTabState();
}

class _IncidentsMonitoringTabState extends State<IncidentsMonitoringTab> {
  late IncidentService _incidentService;
  late Future<List<Incident>> _incidentsFuture;
  String _filterStatus = 'all';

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
              'Incident Monitoring',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All',
                    selected: _filterStatus == 'all',
                    onTap: () {
                      setState(() {
                        _filterStatus = 'all';
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Open',
                    selected: _filterStatus == 'open',
                    onTap: () {
                      setState(() {
                        _filterStatus = 'open';
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'In Progress',
                    selected: _filterStatus == 'in_progress',
                    onTap: () {
                      setState(() {
                        _filterStatus = 'in_progress';
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Resolved',
                    selected: _filterStatus == 'resolved',
                    onTap: () {
                      setState(() {
                        _filterStatus = 'resolved';
                      });
                    },
                  ),
                ],
              ),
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
                    return const Center(child: Text('No incidents found'));
                  }

                  final incidents = snapshot.data!
                      .where((incident) =>
                          _filterStatus == 'all' ||
                          incident.status == _filterStatus)
                      .toList();

                  if (incidents.isEmpty) {
                    return Center(
                        child: Text('No incidents with status $_filterStatus'));
                  }

                  return ListView.builder(
                    itemCount: incidents.length,
                    itemBuilder: (context, index) {
                      return _IncidentMonitoringCard(
                        incident: incidents[index],
                        onStatusChange: (newStatus) {
                          _incidentService
                              .updateIncidentStatus(
                                  incidents[index].id, newStatus)
                              .then((_) {
                            setState(() {
                              _setupIncidentService();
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

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      backgroundColor: Colors.transparent,
      selectedColor: AppTheme.primaryColor,
      side: BorderSide(
        color: selected ? AppTheme.primaryColor : Colors.grey,
      ),
    );
  }
}

class _IncidentMonitoringCard extends StatefulWidget {
  final Incident incident;
  final Function(String) onStatusChange;

  const _IncidentMonitoringCard({
    required this.incident,
    required this.onStatusChange,
  });

  @override
  State<_IncidentMonitoringCard> createState() =>
      _IncidentMonitoringCardState();
}

class _IncidentMonitoringCardState extends State<_IncidentMonitoringCard> {
  late String _selectedStatus;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.incident.status;
  }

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
      child: ExpansionTile(
        title: Text(widget.incident.title),
        subtitle: Text('By: ${widget.incident.userFullName}'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.incident.description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Severity:',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getSeverityColor(widget.incident.severity),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            widget.incident.severity.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Location:',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          widget.incident.location,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Update Status:',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                DropdownButton<String>(
                  value: _selectedStatus,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: 'open', child: Text('Open')),
                    DropdownMenuItem(
                        value: 'in_progress', child: Text('In Progress')),
                    DropdownMenuItem(
                        value: 'resolved', child: Text('Resolved')),
                    DropdownMenuItem(value: 'closed', child: Text('Closed')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _selectedStatus = value;
                      });
                      widget.onStatusChange(value);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
