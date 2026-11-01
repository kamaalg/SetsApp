import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../models/models.dart';
import '../../../services/analytics_service.dart';
import '../../../services/organization_service.dart';
import '../../../providers/auth_provider.dart';
import '../../../config/app_theme.dart';

class DashboardTab extends StatefulWidget {
  const DashboardTab({Key? key}) : super(key: key);

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  late AnalyticsService _analyticsService;
  late OrganizationService _organizationService;
  Future<Map<String, dynamic>?>? _analyticsFuture;
  List<Organization> _organizations = const [];
  int? _selectedOrganizationId;
  bool _loadingOrganizations = true;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final authProvider = context.read<AuthProvider>();
    _analyticsService = AnalyticsService(token: authProvider.token!);
    _organizationService = OrganizationService(token: authProvider.token!);

    final organizations = await _organizationService.getOrganizations();
    if (!mounted) return;

    setState(() {
      _organizations = organizations;
      _selectedOrganizationId ??= authProvider.organizationId;
      _loadingOrganizations = false;
      _loadAnalytics();
    });
  }

  void _loadAnalytics() {
    final authProvider = context.read<AuthProvider>();
    final orgId = _selectedOrganizationId ?? authProvider.organizationId;
    if (orgId == null) {
      _analyticsFuture = Future.value(null);
      return;
    }
    _analyticsFuture = _analyticsService.getOrganizationAnalytics(orgId);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _loadAnalytics();
        });
        if (_analyticsFuture != null) {
          await _analyticsFuture;
        }
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Analytics Dashboard',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (_loadingOrganizations)
              const Center(child: CircularProgressIndicator())
            else ...[
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: DropdownButton<int>(
                  value: _selectedOrganizationId,
                  isExpanded: true,
                  underline: const SizedBox(),
                  hint: const Text('Select Organization'),
                  items: _organizations
                      .map(
                        (org) => DropdownMenuItem<int>(
                          value: org.id,
                          child: Text(org.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _selectedOrganizationId = value;
                      _loadAnalytics();
                    });
                  },
                ),
              ),
              const SizedBox(height: 24),
            ],
            FutureBuilder<Map<String, dynamic>?>(
              future: _analyticsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32.0),
                      child: CircularProgressIndicator(),
                    ),
                  );


                }
                if (!snapshot.hasData || snapshot.data == null) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32.0),
                      child: Text('Unable to load analytics data'),
                    ),
                  );
                }

                final analytics =
                    snapshot.data!['analytics'] as Map<String, dynamic>;
                final incidentsBySeverity =
                    analytics['incidentsBySeverity'] as List? ?? [];
                final incidentsByStatus =
                    analytics['incidentsByStatus'] as List? ?? [];
                final incidentsByLocation =
                    analytics['incidentsByLocation'] as List? ?? [];

                final totalIncidents = incidentsByStatus.isNotEmpty
                    ? incidentsByStatus
                        .fold<int>(0, (sum, item) {
                          final total = item['total'];
                          final count = total is int ? total : (int.tryParse(total.toString()) ?? 0);
                          return sum + count;
                        })
                    : 0;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Summary Stats
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            title: 'Total Incidents',
                            value: totalIncidents.toString(),
                            icon: Icons.warning_amber_rounded,
                            backgroundColor: Colors.red.shade50,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    // INCIDENTS SECTION
                    Text(
                      'Incident Analytics',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Incidents by Severity - Pie Chart
                    if (incidentsBySeverity.isNotEmpty) ...[
                      _ChartCard(
                        title: 'Severity Distribution',
                        child: _SeverityPieChart(
                            incidentsBySeverity: incidentsBySeverity),
                      ),
                      const SizedBox(height: 20),
                    ],
                    // Incidents by Status - Bar Chart
                    if (incidentsByStatus.isNotEmpty) ...[
                      _ChartCard(
                        title: 'Status Overview',
                        child: _StatusBarChart(
                            incidentsByStatus: incidentsByStatus),
                      ),
                      const SizedBox(height: 20),
                    ],
                    // Incidents by Location
                    if (incidentsByLocation.isNotEmpty) ...[
                      _ChartCard(
                        title: 'Incident Hotspots',
                        child: _LocationBarChart(
                            incidentsByLocation: incidentsByLocation),
                      ),
                      const SizedBox(height: 32),
                    ],
                    if (incidentsBySeverity.isEmpty &&
                        incidentsByStatus.isEmpty &&
                        incidentsByLocation.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32.0),
                          child: Text('No analytics data available'),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// Stat Card Widget
class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final Color backgroundColor;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// Chart Card Container
class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _ChartCard({
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

// Severity Pie Chart
class _SeverityPieChart extends StatefulWidget {
  final List<dynamic> incidentsBySeverity;

  const _SeverityPieChart({required this.incidentsBySeverity});

  @override
  State<_SeverityPieChart> createState() => _SeverityPieChartState();
}

class _SeverityPieChartState extends State<_SeverityPieChart> {
  int touchedIndex = -1;

  Color _getSeverityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return Colors.red;
      case 'high':
        return Colors.orange;
      case 'medium':
        return Colors.yellow.shade700;
      case 'low':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  int _getCountValue(dynamic count) {
    if (count is int) return count;
    if (count is double) return count.toInt();
    if (count is String) return int.tryParse(count) ?? 0;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final sections = widget.incidentsBySeverity
        .asMap()
        .entries
        .map((entry) {
      final index = entry.key;
      final item = entry.value as Map<String, dynamic>;
      final severity = item['severity'] as String? ?? 'Unknown';
      final count = _getCountValue(item['count']);

      return PieChartSectionData(
        color: _getSeverityColor(severity),
        value: count.toDouble(),
        title: '$count',
        radius: touchedIndex == index ? 60 : 50,
        titleStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      );
    }).toList();

    return SizedBox(
      height: 300,
      child: PieChart(
        PieChartData(
          sections: sections,
          centerSpaceRadius: 40,
          sectionsSpace: 2,
          pieTouchData: PieTouchData(
            touchCallback: (FlTouchEvent event, pieTouchResponse) {
              setState(() {
                if (event is FlLongPressEnd || event is FlPanEndEvent) {
                  touchedIndex = -1;
                } else if (pieTouchResponse?.touchedSection != null) {
                  touchedIndex = pieTouchResponse!.touchedSection!.touchedSectionIndex;
                }
              });
            },
          ),
        ),
      ),
    );
  }
}

// Status Bar Chart
class _StatusBarChart extends StatelessWidget {
  final List<dynamic> incidentsByStatus;

  const _StatusBarChart({required this.incidentsByStatus});

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'open':
        return Colors.red;
      case 'in_progress':
        return Colors.orange;
      case 'resolved':
        return Colors.green;
      case 'closed':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  int _getCountValue(dynamic total) {
    if (total is int) return total;
    if (total is double) return total.toInt();
    if (total is String) return int.tryParse(total) ?? 0;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final spots = <BarChartGroupData>[];

    for (int i = 0; i < incidentsByStatus.length; i++) {
      final item = incidentsByStatus[i] as Map<String, dynamic>;
      final status = item['status'] as String? ?? 'Unknown';
      final count = _getCountValue(item['total']);

      spots.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: count.toDouble(),
              color: _getStatusColor(status),
              width: 16,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            ),
          ],
        ),
      );
    }

    final maxValue = incidentsByStatus.fold<int>(
        0,
        (max, item) {
          final val = _getCountValue(item['total']);
          return val > max ? val : max;
        });

    return SizedBox(
      height: 300,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: (maxValue + 10).toDouble(),
          barGroups: spots,
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  if (value.toInt() >= 0 &&
                      value.toInt() < incidentsByStatus.length) {
                    final status = incidentsByStatus[value.toInt()]['status']
                        as String? ??
                        'Unknown';
                    return Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        status.replaceAll('_', ' ').toUpperCase(),
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  }
                  return const Text('');
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  return Text('${value.toInt()}',
                      style: const TextStyle(fontSize: 10));
                },
              ),
            ),
          ),
          gridData: const FlGridData(show: true),
          borderData: FlBorderData(show: false),
        ),
      ),
    );
  }
}

// Location Bar Chart (Horizontal)
class _LocationBarChart extends StatelessWidget {
  final List<dynamic> incidentsByLocation;

  const _LocationBarChart({required this.incidentsByLocation});

  int _getCountValue(dynamic count) {
    if (count is int) return count;
    if (count is double) return count.toInt();
    if (count is String) return int.tryParse(count) ?? 0;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final spots = <BarChartGroupData>[];
    final maxCount = incidentsByLocation.fold<int>(
        0,
        (max, item) {
          final val = _getCountValue(item['count']);
          return val > max ? val : max;
        });

    for (int i = 0; i < incidentsByLocation.length; i++) {
      final item = incidentsByLocation[i] as Map<String, dynamic>;
      final location = item['location'] as String? ?? 'Unknown';
      final count = _getCountValue(item['count']);

      spots.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: count.toDouble(),
              color: Colors.red.withOpacity(0.8 - (i * 0.08)),
              width: 20,
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(6)),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: incidentsByLocation.length < 5
          ? 250
          : (incidentsByLocation.length * 50).toDouble(),
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: (maxCount + 2).toDouble(),
          barGroups: spots,
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  return Text('${value.toInt() + 1}',
                      style: const TextStyle(fontSize: 10));
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  return Text('${value.toInt()}',
                      style: const TextStyle(fontSize: 10));
                },
              ),
            ),
            rightTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  if (value.toInt() >= 0 &&
                      value.toInt() < incidentsByLocation.length) {
                    final location = incidentsByLocation[value.toInt()]
                            ['location'] as String? ??
                        'Unknown';
                    return Padding(
                      padding: const EdgeInsets.only(left: 8.0),
                      child: Text(
                        location.length > 15
                            ? '${location.substring(0, 12)}...'
                            : location,
                        style: const TextStyle(fontSize: 9),
                      ),
                    );
                  }
                  return const Text('');
                },
              ),
            ),
          ),
          gridData: const FlGridData(show: true),
          borderData: FlBorderData(show: false),
        ),
      ),
    );
  }
}
