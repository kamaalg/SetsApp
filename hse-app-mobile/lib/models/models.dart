class User {
  final int id;
  final String email;
  final String firstName;
  final String lastName;
  final String role;
  final int organizationId;

  User({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.role,
    required this.organizationId,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? 0,
      email: json['email'] ?? '',
      firstName: json['first_name'] ?? json['firstName'] ?? '',
      lastName: json['last_name'] ?? json['lastName'] ?? '',
      role: json['role'] ?? 'auditor',
      organizationId: json['organization_id'] ?? json['organizationId'] ?? 0,
    );
  }

  String get fullName => '$firstName $lastName';
}

class Organization {
  final int id;
  final String name;
  final String? description;
  final String? notificationEmail;
  final DateTime createdAt;

  Organization({
    required this.id,
    required this.name,
    this.description,
    this.notificationEmail,
    required this.createdAt,
  });

  factory Organization.fromJson(Map<String, dynamic> json) {
    return Organization(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      description: json['description'],
      notificationEmail:
          json['notification_email'] ?? json['notificationEmail'],
      createdAt: DateTime.parse(
        json['created_at'] ?? DateTime.now().toString(),
      ),
    );
  }
}

class Incident {
  final String id;
  final String title;
  final String description;
  final String severity;
  final String location;
  final String status;
  final int userId;
  final int organizationId;
  final DateTime createdAt;
  final String? firstName;
  final String? lastName;
  final List<String>? attachments;

  Incident({
    required this.id,
    required this.title,
    required this.description,
    required this.severity,
    required this.location,
    required this.status,
    required this.userId,
    required this.organizationId,
    required this.createdAt,
    this.firstName,
    this.lastName,
    this.attachments,
  });

  factory Incident.fromJson(Map<String, dynamic> json) {
    return Incident(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      severity: json['severity'] ?? 'low',
      location: json['location'] ?? '',
      status: json['status'] ?? 'open',
      userId: json['user_id'] ?? 0,
      organizationId: json['organization_id'] ?? 0,
      createdAt: DateTime.parse(
        json['created_at'] ?? DateTime.now().toString(),
      ),
      firstName: json['first_name'],
      lastName: json['last_name'],
    );
  }

  String get userFullName => '$firstName $lastName';
}

class AuditReport {
  final String id;
  final String title;
  final String description;
  final DateTime? inspectionDate;
  final String? location;
  final String? inspectionType;
  final Map<String, dynamic>? additionalData;
  final String status;
  final DateTime? completedAt;
  final String? checklistTitle;
  final int userId;
  final int organizationId;
  final DateTime createdAt;
  final String? firstName;
  final String? lastName;

  AuditReport({
    required this.id,
    required this.title,
    required this.description,
    this.inspectionDate,
    this.location,
    this.inspectionType,
    this.additionalData,
    this.status = 'in_progress',
    this.completedAt,
    this.checklistTitle,
    required this.userId,
    required this.organizationId,
    required this.createdAt,
    this.firstName,
    this.lastName,
  });

  factory AuditReport.fromJson(Map<String, dynamic> json) {
    return AuditReport(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      inspectionDate: json['inspection_date'] != null
          ? DateTime.parse(json['inspection_date'].toString())
          : null,
      location: json['location'],
      inspectionType: json['inspection_type'],
      additionalData: json['additional_data'] is Map<String, dynamic>
          ? json['additional_data'] as Map<String, dynamic>
          : null,
      status: json['status']?.toString() ?? 'in_progress',
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'].toString())
          : null,
      checklistTitle: json['checklist_title'],
      userId: json['user_id'] ?? 0,
      organizationId: json['organization_id'] ?? 0,
      createdAt: DateTime.parse(
        json['created_at'] ?? DateTime.now().toString(),
      ),
      firstName: json['first_name'],
      lastName: json['last_name'],
    );
  }

  String get userFullName => '$firstName $lastName';
}

class InspectionAction {
  final DateTime actionDate;
  final String responsiblePerson;
  final String description;
  final String priority;

  InspectionAction({
    required this.actionDate,
    required this.responsiblePerson,
    required this.description,
    required this.priority,
  });

  factory InspectionAction.fromJson(Map<String, dynamic> json) {
    return InspectionAction(
      actionDate: DateTime.parse(json['actionDate'].toString()),
      responsiblePerson: json['responsiblePerson']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      priority: json['priority']?.toString() ?? 'low',
    );
  }
}

class InspectionCheck {
  final int id;
  final String name;
  final int orderIndex;
  final String? response;
  final String? notes;
  final InspectionAction? action;

  InspectionCheck({
    required this.id,
    required this.name,
    required this.orderIndex,
    this.response,
    this.notes,
    this.action,
  });

  factory InspectionCheck.fromJson(Map<String, dynamic> json) {
    InspectionAction? parsedAction;
    if (json['action_id'] != null) {
      parsedAction = InspectionAction(
        actionDate: DateTime.parse(json['action_date'].toString()),
        responsiblePerson: json['responsible_person']?.toString() ?? '',
        description: json['action_description']?.toString() ?? '',
        priority: json['priority']?.toString() ?? 'low',
      );
    }

    return InspectionCheck(
      id: json['id'] ?? 0,
      name: json['item_text']?.toString() ?? json['name']?.toString() ?? '',
      orderIndex: json['order_index'] ?? json['orderIndex'] ?? 0,
      response: json['response']?.toString(),
      notes: json['notes']?.toString(),
      action: parsedAction,
    );
  }
}

class ChecklistSection {
  final int id;
  final String title;
  final int orderIndex;
  final List<InspectionCheck> checks;

  ChecklistSection({
    required this.id,
    required this.title,
    required this.orderIndex,
    required this.checks,
  });

  factory ChecklistSection.fromJson(Map<String, dynamic> json) {
    return ChecklistSection(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      orderIndex: json['orderIndex'] ?? json['order_index'] ?? 0,
      checks: (json['checks'] as List<dynamic>?)
              ?.map((item) => InspectionCheck.fromJson(
                  Map<String, dynamic>.from(item as Map)))
              .toList() ??
          [],
    );
  }

  int get answeredChecks =>
      checks.where((c) => c.response != null && c.response!.isNotEmpty).length;

  bool get allAnswered => checks.isNotEmpty && answeredChecks == checks.length;
}

class InspectionFieldOption {
  final String key;
  final String label;
  final String type;
  final bool required;
  final List<String> options;

  InspectionFieldOption({
    required this.key,
    required this.label,
    required this.type,
    required this.required,
    required this.options,
  });

  factory InspectionFieldOption.fromJson(Map<String, dynamic> json) {
    return InspectionFieldOption(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      type: json['type']?.toString() ?? 'text',
      required: json['required'] == true,
      options: (json['options'] as List<dynamic>?)
              ?.map((item) => item.toString())
              .toList() ??
          [],
    );
  }
}

class InspectionOptions {
  final List<String> locations;
  final List<String> inspectionTypes;
  final List<InspectionFieldOption> additionalFields;
  final List<ChecklistOption> checklists;

  InspectionOptions({
    required this.locations,
    required this.inspectionTypes,
    required this.additionalFields,
    required this.checklists,
  });

  factory InspectionOptions.fromJson(Map<String, dynamic> json) {
    return InspectionOptions(
      locations: (json['locations'] as List<dynamic>?)
              ?.map((item) => item.toString())
              .toList() ??
          [],
      inspectionTypes: (json['inspectionTypes'] as List<dynamic>?)
              ?.map((item) => item.toString())
              .toList() ??
          [],
      additionalFields: (json['additionalFields'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((item) => InspectionFieldOption.fromJson(
                  Map<String, dynamic>.from(item)))
              .toList() ??
          [],
      checklists: (json['checklists'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((item) =>
                  ChecklistOption.fromJson(Map<String, dynamic>.from(item)))
              .toList() ??
          [],
    );
  }
}

class ChecklistOption {
  final String id;
  final String title;
  final String checklistType;
  final int questionCount;

  ChecklistOption({
    required this.id,
    required this.title,
    required this.checklistType,
    required this.questionCount,
  });

  factory ChecklistOption.fromJson(Map<String, dynamic> json) {
    return ChecklistOption(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      checklistType: json['checklist_type']?.toString() ??
          json['checklistType']?.toString() ??
          'General Inspection',
      questionCount: json['question_count'] ?? json['questionCount'] ?? 0,
    );
  }
}

class Checklist {
  final String id;
  final String title;
  final String? description;
  final int organizationId;
  final List<ChecklistItem>? items;
  final DateTime createdAt;

  Checklist({
    required this.id,
    required this.title,
    this.description,
    required this.organizationId,
    this.items,
    required this.createdAt,
  });

  factory Checklist.fromJson(Map<String, dynamic> json) {
    return Checklist(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'],
      organizationId: json['organization_id'] ?? 0,
      createdAt: DateTime.parse(
        json['created_at'] ?? DateTime.now().toString(),
      ),
    );
  }
}

class ChecklistItem {
  final int id;
  final String itemText;
  final int orderIndex;

  ChecklistItem({
    required this.id,
    required this.itemText,
    required this.orderIndex,
  });

  factory ChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChecklistItem(
      id: json['id'] ?? 0,
      itemText: json['item_text'] ?? '',
      orderIndex: json['order_index'] ?? 0,
    );
  }
}
