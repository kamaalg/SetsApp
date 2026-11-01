import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/checklist_service.dart';
import '../../services/organization_service.dart';
import 'manage_checklist_items_screen.dart';

class ManageChecklistsScreen extends StatefulWidget {
  const ManageChecklistsScreen({Key? key}) : super(key: key);

  @override
  State<ManageChecklistsScreen> createState() => _ManageChecklistsScreenState();
}

class _ManageChecklistsScreenState extends State<ManageChecklistsScreen> {
  late ChecklistService _checklistService;
  late OrganizationService _organizationService;
  late Future<List<Checklist>> _checklistsFuture;
  List<Organization> _organizations = const [];
  int? _selectedOrganizationId;
  bool _loadingOrganizations = true;

  @override
  void initState() {
    super.initState();
    _loadChecklists();
  }

  void _loadChecklists() {
    final authProvider = context.read<AuthProvider>();
    _checklistService = ChecklistService(token: authProvider.token!);

    final orgId = _selectedOrganizationId ?? authProvider.organizationId;
    if (orgId == null) {
      _checklistsFuture = Future.value(const []);
      return;
    }

    _checklistsFuture = _checklistService.getChecklists(orgId);
  }

  Future<void> _openChecklistForm({Checklist? checklist}) async {
    final isEditing = checklist != null;

    final titleController = TextEditingController(text: checklist?.title ?? '');
    final descriptionController =
        TextEditingController(text: checklist?.description ?? '');
    final typeController = TextEditingController(text: 'General Inspection');

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEditing ? 'Edit Checklist' : 'Add Checklist'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descriptionController,
                decoration: const InputDecoration(labelText: 'Description'),
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: typeController,
                decoration: const InputDecoration(labelText: 'Checklist Type'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(isEditing ? 'Save' : 'Create'),
          ),
        ],
      ),
    );

    if (saved != true) return;

    final orgId = _selectedOrganizationId;
    if (orgId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select organization first')),
      );
      return;
    }

    if (titleController.text.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Checklist title is required')),
      );
      return;
    }

    final result = isEditing
        ? await _checklistService.updateChecklist(
            checklistId: checklist.id,
            title: titleController.text.trim(),
            description: descriptionController.text.trim(),
            checklistType: typeController.text.trim().isEmpty
                ? 'General Inspection'
                : typeController.text.trim(),
          )
        : await _checklistService.createChecklist(
            title: titleController.text.trim(),
            description: descriptionController.text.trim(),
            organizationId: orgId,
            checklistType: typeController.text.trim().isEmpty
                ? 'General Inspection'
                : typeController.text.trim(),
          );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'] ?? 'Operation completed')),
    );

    if (result['success'] == true) {
      setState(_loadChecklists);
    }
  }

  Future<void> _deleteChecklist(Checklist checklist) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete Checklist'),
            content: Text('Delete "${checklist.title}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) return;

    final result = await _checklistService.deleteChecklist(checklist.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'] ?? 'Operation completed')),
    );
    if (result['success'] == true) {
      setState(_loadChecklists);
    }
  }

  Future<void> _loadOrganizations() async {
    final authProvider = context.read<AuthProvider>();
    _organizationService = OrganizationService(token: authProvider.token!);
    final organizations = await _organizationService.getOrganizations();

    if (!mounted) return;

    setState(() {
      _organizations = organizations;
      _selectedOrganizationId ??= authProvider.organizationId;
      _loadingOrganizations = false;
      _loadChecklists();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadingOrganizations) {
      _loadOrganizations();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Checklists'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openChecklistForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Checklist'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(_loadChecklists);
          await _checklistsFuture;
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_loadingOrganizations)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              DropdownButtonFormField<int>(
                value: _selectedOrganizationId,
                decoration: const InputDecoration(
                  labelText: 'Organization',
                  border: OutlineInputBorder(),
                ),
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
                    _loadChecklists();
                  });
                },
              ),
              const SizedBox(height: 16),
              FutureBuilder<List<Checklist>>(
                future: _checklistsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final checklists = snapshot.data ?? const <Checklist>[];

                  if (checklists.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.only(top: 100),
                      child: Center(child: Text('No checklists found')),
                    );
                  }

                  return Column(
                    children: checklists
                        .map(
                          (checklist) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              child: ListTile(
                                leading: const Icon(Icons.checklist),
                                title: Text(
                                  checklist.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  checklist.description?.trim().isNotEmpty ==
                                          true
                                      ? checklist.description!
                                      : 'No description',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          ManageChecklistItemsScreen(
                                        checklist: checklist,
                                      ),
                                    ),
                                  );
                                },
                                trailing: PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _openChecklistForm(checklist: checklist);
                                    } else if (value == 'delete') {
                                      _deleteChecklist(checklist);
                                    } else if (value == 'items') {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              ManageChecklistItemsScreen(
                                            checklist: checklist,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'items',
                                      child: Text('Manage Items'),
                                    ),
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Edit'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
