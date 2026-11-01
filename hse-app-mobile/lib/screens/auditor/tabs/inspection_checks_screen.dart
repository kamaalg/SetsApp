import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/models.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/audit_service.dart';

class InspectionChecksScreen extends StatefulWidget {
  final AuditReport inspection;

  const InspectionChecksScreen({
    Key? key,
    required this.inspection,
  }) : super(key: key);

  @override
  State<InspectionChecksScreen> createState() => _InspectionChecksScreenState();
}

class _InspectionChecksScreenState extends State<InspectionChecksScreen> {
  late AuditService _auditService;
  bool _isLoading = true;
  bool _isCompleting = false;
  List<ChecklistSection> _sections = [];
  AuditReport? _inspection;

  @override
  void initState() {
    super.initState();
    final authProvider = context.read<AuthProvider>();
    _auditService = AuditService(token: authProvider.token!);
    _loadChecks();
  }

  Future<void> _loadChecks() async {
    setState(() {
      _isLoading = true;
    });

    final result =
        await _auditService.getInspectionChecks(widget.inspection.id);

    if (!mounted) return;

    if (result['success'] == true) {
      setState(() {
        _inspection = result['inspection'] as AuditReport;
        _sections = result['sections'] as List<ChecklistSection>;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? 'Failed to load checks')),
      );
    }

    setState(() {
      _isLoading = false;
    });
  }

  int get _totalChecks {
    return _sections.fold<int>(0, (sum, s) => sum + s.checks.length);
  }

  int get _answeredChecks {
    return _sections.fold<int>(0, (sum, s) => sum + s.answeredChecks);
  }

  bool get _allChecksAnswered {
    if (_totalChecks == 0) return false;
    return _answeredChecks == _totalChecks;
  }

  Future<void> _completeInspection() async {
    if (!_allChecksAnswered) return;

    setState(() {
      _isCompleting = true;
    });

    final result = await _auditService.completeInspection(widget.inspection.id);

    if (!mounted) return;

    setState(() {
      _isCompleting = false;
    });

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inspection completed successfully')),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Failed to complete inspection'),
        ),
      );
    }
  }

  Color _responseColor(String? response) {
    switch (response) {
      case 'yes':
        return Colors.green;
      case 'no':
        return Colors.red;
      case 'na':
        return Colors.grey;
      default:
        return Colors.orange;
    }
  }

  String _responseText(String? response) {
    switch (response) {
      case 'yes':
        return 'Satisfied';
      case 'no':
        return 'Not satisfied';
      case 'na':
        return 'N/A';
      default:
        return 'Pending';
    }
  }

  @override
  Widget build(BuildContext context) {
    final inspection = _inspection ?? widget.inspection;

    return Scaffold(
      appBar: AppBar(
        title: Text(inspection.title),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Checks ($_answeredChecks/$_totalChecks)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (inspection.status == 'completed')
                        const Chip(
                          label: Text('Completed'),
                          backgroundColor: Color(0xFFD1FAE5),
                        )
                      else
                        const Chip(
                          label: Text('In progress'),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _sections.length,
                    itemBuilder: (context, sectionIndex) {
                      final section = _sections[sectionIndex];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 10),
                            child: Text(
                              section.title,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          ...List.generate(
                            section.checks.length,
                            (checkIndex) {
                              final check = section.checks[checkIndex];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  title: Text(check.name),
                                  subtitle: Text(_responseText(check.response)),
                                  leading: CircleAvatar(
                                    radius: 14,
                                    backgroundColor:
                                        _responseColor(check.response),
                                    child: Text(
                                      '✓',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => CheckResponseScreen(
                                          inspectionId: widget.inspection.id,
                                          section: section,
                                          check: check,
                                          readOnly:
                                              inspection.status == 'completed',
                                        ),
                                      ),
                                    );
                                    await _loadChecks();
                                  },
                                ),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: inspection.status == 'completed' ||
                                !_allChecksAnswered ||
                                _isCompleting
                            ? null
                            : _completeInspection,
                        child: _isCompleting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Submit Inspection'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class CheckResponseScreen extends StatefulWidget {
  final String inspectionId;
  final ChecklistSection section;
  final InspectionCheck check;
  final bool readOnly;

  const CheckResponseScreen({
    Key? key,
    required this.inspectionId,
    required this.section,
    required this.check,
    required this.readOnly,
  }) : super(key: key);

  @override
  State<CheckResponseScreen> createState() => _CheckResponseScreenState();
}

class _CheckResponseScreenState extends State<CheckResponseScreen> {
  late AuditService _auditService;
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  final _actionDateController = TextEditingController();
  final _responsibleController = TextEditingController();
  final _actionDescriptionController = TextEditingController();

  String? _response;
  String _priority = 'medium';
  DateTime? _actionDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final authProvider = context.read<AuthProvider>();
    _auditService = AuditService(token: authProvider.token!);

    _response = widget.check.response;
    _notesController.text = widget.check.notes ?? '';

    if (widget.check.action != null) {
      final action = widget.check.action!;
      _actionDate = action.actionDate;
      _actionDateController.text = _formatDate(action.actionDate);
      _responsibleController.text = action.responsiblePerson;
      _actionDescriptionController.text = action.description;
      _priority = action.priority;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    _actionDateController.dispose();
    _responsibleController.dispose();
    _actionDescriptionController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  Future<void> _pickActionDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _actionDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );

    if (picked != null) {
      setState(() {
        _actionDate = picked;
        _actionDateController.text = _formatDate(picked);
      });
    }
  }

  Future<void> _save() async {
    if (widget.readOnly) {
      Navigator.pop(context);
      return;
    }

    if (_response == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select Yes, No, or N/A')),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    Map<String, dynamic>? actionPayload;
    if (_response == 'no') {
      actionPayload = {
        'date': _formatDate(_actionDate!),
        'responsiblePerson': _responsibleController.text.trim(),
        'description': _actionDescriptionController.text.trim(),
        'priority': _priority,
      };
    }

    final result = await _auditService.submitCheckResponse(
      inspectionId: widget.inspectionId,
      checkItemId: widget.check.id,
      response: _response!,
      notes: _notesController.text.trim(),
      action: actionPayload,
    );

    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    if (result['success'] == true) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? 'Failed to save response')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.section.title),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.check.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              if (widget.readOnly)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child:
                      const Text('Inspection completed. Viewing answers only.'),
                ),
              Text(
                'Result',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('✔ Satisfied'),
                    selected: _response == 'yes',
                    selectedColor: Colors.green.shade200,
                    onSelected: widget.readOnly
                        ? null
                        : (_) => setState(() => _response = 'yes'),
                  ),
                  ChoiceChip(
                    label: const Text('✖ Not satisfied'),
                    selected: _response == 'no',
                    selectedColor: Colors.red.shade200,
                    onSelected: widget.readOnly
                        ? null
                        : (_) => setState(() => _response = 'no'),
                  ),
                  ChoiceChip(
                    label: const Text('N/A'),
                    selected: _response == 'na',
                    selectedColor: Colors.grey.shade300,
                    onSelected: widget.readOnly
                        ? null
                        : (_) => setState(() => _response = 'na'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                readOnly: widget.readOnly,
                enabled: !widget.readOnly,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
                maxLines: 2,
              ),
              if (_response == 'no') ...[
                const SizedBox(height: 20),
                Text(
                  'Action',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _actionDateController,
                  readOnly: true,
                  onTap: widget.readOnly ? null : _pickActionDate,
                  enabled: !widget.readOnly,
                  decoration: const InputDecoration(
                    labelText: 'Date *',
                    suffixIcon: Icon(Icons.calendar_today),
                  ),
                  validator: (value) {
                    if (_response == 'no' &&
                        (value == null || value.trim().isEmpty)) {
                      return 'Action date is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _responsibleController,
                  readOnly: widget.readOnly,
                  enabled: !widget.readOnly,
                  decoration: const InputDecoration(
                    labelText: 'Responsible Person *',
                  ),
                  validator: (value) {
                    if (_response == 'no' &&
                        (value == null || value.trim().isEmpty)) {
                      return 'Responsible person is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _actionDescriptionController,
                  readOnly: widget.readOnly,
                  enabled: !widget.readOnly,
                  decoration: const InputDecoration(
                    labelText: 'Description *',
                  ),
                  maxLines: 3,
                  validator: (value) {
                    if (_response == 'no' &&
                        (value == null || value.trim().isEmpty)) {
                      return 'Description is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _priority,
                  onChanged: widget.readOnly
                      ? null
                      : (value) {
                          setState(() {
                            _priority = value ?? 'medium';
                          });
                        },
                  disabledHint: Text(_priority),
                  decoration: const InputDecoration(
                    labelText: 'Priority *',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'low', child: Text('Low')),
                    DropdownMenuItem(value: 'medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'high', child: Text('High')),
                    DropdownMenuItem(
                        value: 'critical', child: Text('Critical')),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: widget.readOnly
                    ? OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Back'),
                      )
                    : ElevatedButton(
                        onPressed: _isSaving ? null : _save,
                        child: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Save Check'),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
