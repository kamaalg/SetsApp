import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/models.dart';
import '../../../services/audit_service.dart';
import '../../../providers/auth_provider.dart';

class CreateAuditScreen extends StatefulWidget {
  const CreateAuditScreen({Key? key}) : super(key: key);

  @override
  State<CreateAuditScreen> createState() => _CreateAuditScreenState();
}

class _CreateAuditScreenState extends State<CreateAuditScreen> {
  final _formKey = GlobalKey<FormState>();
  late AuditService _auditService;

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _inspectionDateController = TextEditingController();
  final Map<String, TextEditingController> _additionalTextControllers = {};

  String? _selectedLocation;
  String? _selectedInspectionType;
  String? _selectedChecklistId;
  DateTime? _inspectionDate;
  InspectionOptions? _inspectionOptions;
  Map<String, dynamic> _additionalFieldValues = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final authProvider = context.read<AuthProvider>();
    _auditService = AuditService(token: authProvider.token!);
    _loadInspectionOptions();
  }

  Future<void> _loadInspectionOptions() async {
    final authProvider = context.read<AuthProvider>();
    final options =
        await _auditService.getInspectionOptions(authProvider.organizationId!);

    if (!mounted) return;

    setState(() {
      _inspectionOptions = options ??
          InspectionOptions(
            locations: const ['Main Site'],
            inspectionTypes: const ['General Inspection'],
            additionalFields: const [],
            checklists: const [],
          );

      _selectedLocation = _inspectionOptions!.locations.isNotEmpty
          ? _inspectionOptions!.locations.first
          : null;

      _selectedInspectionType = _inspectionOptions!.inspectionTypes.isNotEmpty
          ? _inspectionOptions!.inspectionTypes.first
          : null;

      final filtered = _filteredChecklists;
      _selectedChecklistId = filtered.isNotEmpty ? filtered.first.id : null;
    });
  }

  List<ChecklistOption> get _filteredChecklists {
    final options = _inspectionOptions;
    if (options == null) return const [];

    final selectedType = _selectedInspectionType;
    if (selectedType == null || selectedType.isEmpty) {
      return options.checklists;
    }

    return options.checklists
        .where((c) => c.checklistType == selectedType)
        .toList();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _inspectionDateController.dispose();
    for (final controller in _additionalTextControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  Future<void> _pickInspectionDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _inspectionDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );

    if (picked != null) {
      setState(() {
        _inspectionDate = picked;
        _inspectionDateController.text = _formatDate(picked);
      });
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_inspectionDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an inspection date')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = context.read<AuthProvider>();

      final result = await _auditService.createAudit(
        title: _titleController.text,
        description: _descriptionController.text,
        checklistId: _selectedChecklistId,
        organizationId: authProvider.organizationId!,
        inspectionDate: _formatDate(_inspectionDate!),
        location: _selectedLocation ?? '',
        inspectionType: _selectedInspectionType ?? '',
        additionalData: _additionalFieldValues,
      );

      if (result['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Inspection created successfully')),
          );
          Navigator.pop(context);
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content:
                    Text(result['message'] ?? 'Failed to create inspection')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Inspection'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Inspection Title',
                  hintText: 'Enter inspection title',
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Title is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Describe the inspection',
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Description is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _inspectionDateController,
                readOnly: true,
                onTap: _pickInspectionDate,
                decoration: const InputDecoration(
                  labelText: 'Inspection Date *',
                  hintText: 'Tap to select date',
                  suffixIcon: Icon(Icons.calendar_today),
                ),
                validator: (value) {
                  if (_inspectionDate == null ||
                      value == null ||
                      value.trim().isEmpty) {
                    return 'Please select inspection date';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedLocation,
                decoration: const InputDecoration(
                  labelText: 'Location *',
                ),
                items: (_inspectionOptions?.locations ?? const <String>[])
                    .map(
                      (location) => DropdownMenuItem(
                        value: location,
                        child: Text(location),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedLocation = value;
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select a location';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedInspectionType,
                decoration: const InputDecoration(
                  labelText: 'Inspection Type *',
                ),
                items: (_inspectionOptions?.inspectionTypes ?? const <String>[])
                    .map(
                      (type) => DropdownMenuItem(
                        value: type,
                        child: Text(type),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedInspectionType = value;
                    final filtered = _filteredChecklists;
                    _selectedChecklistId =
                        filtered.isNotEmpty ? filtered.first.id : null;
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select an inspection type';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _buildAdditionalFields(),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submitForm,
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Create Inspection'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdditionalFields() {
    final fields =
        _inspectionOptions?.additionalFields ?? const <InspectionFieldOption>[];

    if (fields.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Additional Data',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 12),
        ...fields.map((field) {
          if (field.type == 'select' && field.options.isNotEmpty) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                value: _additionalFieldValues[field.key] as String?,
                decoration: InputDecoration(
                  labelText: field.label,
                ),
                items: field.options
                    .map(
                      (option) => DropdownMenuItem(
                        value: option,
                        child: Text(option),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _additionalFieldValues[field.key] = value;
                  });
                },
                validator: (value) {
                  if (field.required && (value == null || value.isEmpty)) {
                    return '${field.label} is required';
                  }
                  return null;
                },
              ),
            );
          }

          _additionalTextControllers.putIfAbsent(
            field.key,
            () => TextEditingController(
              text: _additionalFieldValues[field.key]?.toString() ?? '',
            ),
          );

          final controller = _additionalTextControllers[field.key]!;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextFormField(
              controller: controller,
              decoration: InputDecoration(
                labelText: field.label,
              ),
              onChanged: (value) {
                _additionalFieldValues[field.key] = value;
              },
              validator: (value) {
                if (field.required && (value == null || value.trim().isEmpty)) {
                  return '${field.label} is required';
                }
                return null;
              },
            ),
          );
        }),
      ],
    );
  }
}
