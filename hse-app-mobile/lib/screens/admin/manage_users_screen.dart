import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/organization_service.dart';
import '../../services/user_service.dart';

class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({Key? key}) : super(key: key);

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  late UserService _userService;
  late OrganizationService _organizationService;
  late Future<List<User>> _usersFuture;
  List<Organization> _organizations = const [];
  int? _selectedOrganizationId;
  bool _loadingOrganizations = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  void _loadUsers() {
    final authProvider = context.read<AuthProvider>();
    _userService = UserService(token: authProvider.token!);

    final orgId = _selectedOrganizationId ?? authProvider.organizationId;
    if (orgId == null) {
      _usersFuture = Future.value(const []);
      return;
    }

    _usersFuture = _userService.getOrganizationUsers(orgId);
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
      _loadUsers();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadingOrganizations) {
      _loadOrganizations();
    }
  }

  Future<void> _openUserForm({User? user}) async {
    final isEditing = user != null;

    final emailController = TextEditingController(text: user?.email ?? '');
    final firstNameController =
        TextEditingController(text: user?.firstName ?? '');
    final lastNameController =
        TextEditingController(text: user?.lastName ?? '');
    final passwordController = TextEditingController();

    String selectedRole = user?.role ?? 'auditor';

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocalState) {
            return AlertDialog(
              title: Text(isEditing ? 'Edit User' : 'Add User'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: firstNameController,
                      decoration:
                          const InputDecoration(labelText: 'First Name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: lastNameController,
                      decoration: const InputDecoration(labelText: 'Last Name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText:
                            isEditing ? 'Password (optional)' : 'Password',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: selectedRole,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: const [
                        DropdownMenuItem(
                            value: 'auditor', child: Text('auditor')),
                        DropdownMenuItem(
                            value: 'org_admin', child: Text('org_admin')),
                        DropdownMenuItem(value: 'admin', child: Text('admin')),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setLocalState(() {
                          selectedRole = value;
                        });
                      },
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
            );
          },
        );
      },
    );

    if (saved != true) return;

    final selectedOrg = _selectedOrganizationId;
    if (selectedOrg == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select organization first')),
      );
      return;
    }

    if (firstNameController.text.trim().isEmpty ||
        lastNameController.text.trim().isEmpty ||
        emailController.text.trim().isEmpty ||
        (!isEditing && passwordController.text.trim().isEmpty)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields')),
      );
      return;
    }

    Map<String, dynamic> result;
    if (isEditing) {
      result = await _userService.updateUser(
        userId: user.id,
        email: emailController.text.trim(),
        firstName: firstNameController.text.trim(),
        lastName: lastNameController.text.trim(),
        role: selectedRole,
        organizationId: selectedOrg,
        password: passwordController.text.trim().isEmpty
            ? null
            : passwordController.text.trim(),
      );
    } else {
      result = await _userService.createUser(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
        firstName: firstNameController.text.trim(),
        lastName: lastNameController.text.trim(),
        role: selectedRole,
        organizationId: selectedOrg,
      );
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'] ?? 'Operation completed')),
    );

    if (result['success'] == true) {
      setState(_loadUsers);
    }
  }

  Future<void> _deleteUser(User user) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete User'),
            content: Text('Delete ${user.fullName} (${user.email})?'),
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

    final result = await _userService.deleteUser(user.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'] ?? 'Operation completed')),
    );
    if (result['success'] == true) {
      setState(_loadUsers);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Users'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openUserForm(),
        icon: const Icon(Icons.person_add),
        label: const Text('Add User'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(_loadUsers);
          await _usersFuture;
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
                    _loadUsers();
                  });
                },
              ),
              const SizedBox(height: 16),
              FutureBuilder<List<User>>(
                future: _usersFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final users = snapshot.data ?? const <User>[];

                  if (users.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.only(top: 100),
                      child: Center(
                        child: Text('No users found in this organization'),
                      ),
                    );
                  }

                  return Column(
                    children: users
                        .map(
                          (user) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  child: Text(_avatarInitial(user)),
                                ),
                                title: Text(user.fullName.trim().isEmpty
                                    ? user.email
                                    : user.fullName),
                                subtitle:
                                    Text('${user.email}\nRole: ${user.role}'),
                                isThreeLine: true,
                                trailing: PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _openUserForm(user: user);
                                    } else if (value == 'delete') {
                                      _deleteUser(user);
                                    }
                                  },
                                  itemBuilder: (context) => const [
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

  String _avatarInitial(User user) {
    final source = user.firstName.trim().isNotEmpty
        ? user.firstName.trim()
        : user.email.trim();
    if (source.isEmpty) return '?';
    return source.substring(0, 1).toUpperCase();
  }
}
