import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../config/app_theme.dart';
import 'tabs/incidents_tab.dart';
import 'tabs/audits_tab.dart';
import 'tabs/profile_tab.dart';

class AuditorHomeScreen extends StatefulWidget {
  const AuditorHomeScreen({Key? key}) : super(key: key);

  @override
  State<AuditorHomeScreen> createState() => _AuditorHomeScreenState();
}

class _AuditorHomeScreenState extends State<AuditorHomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _tabs = [
    const IncidentsTab(),
    const AuditsTab(),
    const ProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('HSE App - Auditor'),
        centerTitle: true,
        elevation: 0,
      ),
      body: _tabs[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.report),
            label: 'Incidents',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.checklist),
            label: 'Audits',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
