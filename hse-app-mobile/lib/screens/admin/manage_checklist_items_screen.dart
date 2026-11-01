import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/checklist_service.dart';

class ManageChecklistItemsScreen extends StatefulWidget {
  final Checklist checklist;

  const ManageChecklistItemsScreen({
    Key? key,
    required this.checklist,
  }) : super(key: key);

  @override
  State<ManageChecklistItemsScreen> createState() =>
      _ManageChecklistItemsScreenState();
}

class _ManageChecklistItemsScreenState extends State<ManageChecklistItemsScreen> {
  late ChecklistService _checklistService;
  List<ChecklistItem> _items = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    final authProvider = context.read<AuthProvider>();
    _checklistService = ChecklistService(token: authProvider.token!);
    _loadItems();
  }

  Future<void> _loadItems() async {
    final details = await _checklistService.getChecklistDetails(widget.checklist.id);

    final parsedItems = (details?['items'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((json) => ChecklistItem.fromJson(Map<String, dynamic>.from(json)))
        .toList();

    parsedItems.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    if (!mounted) return;
    setState(() {
      _items = parsedItems;
      _isLoading = false;
    });
  }

  Future<void> _openItemForm({ChecklistItem? item}) async {
    final isEditing = item != null;

    final textController = TextEditingController(text: item?.itemText ?? '');
    final orderController =
        TextEditingController(text: (item?.orderIndex ?? _items.length).toString());

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEditing ? 'Edit Checklist Item' : 'Add Checklist Item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: textController,
              decoration: const InputDecoration(labelText: 'Item text'),
              minLines: 2,
              maxLines: 4,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: orderController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Order index'),
            ),
          ],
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

    final itemText = textController.text.trim();
    final orderIndex = int.tryParse(orderController.text.trim()) ?? _items.length;

    if (itemText.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item text is required')),
      );
      return;
    }

    final result = isEditing
        ? await _checklistService.updateChecklistItem(
            checklistId: widget.checklist.id,
            itemId: item.id,
            itemText: itemText,
            orderIndex: orderIndex,
          )
        : await _checklistService.addChecklistItem(
            checklistId: widget.checklist.id,
            itemText: itemText,
            orderIndex: orderIndex,
          );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'] ?? 'Operation completed')),
    );

    if (result['success'] == true) {
      setState(() {
        _isLoading = true;
      });
      await _loadItems();
    }
  }

  Future<void> _deleteItem(ChecklistItem item) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete Checklist Item'),
            content: Text('Delete this item?\n\n${item.itemText}'),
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

    final result = await _checklistService.deleteChecklistItem(
      checklistId: widget.checklist.id,
      itemId: item.id,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'] ?? 'Operation completed')),
    );

    if (result['success'] == true) {
      setState(() {
        _isLoading = true;
      });
      await _loadItems();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Checklist Items'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openItemForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadItems,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    widget.checklist.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.checklist.description?.trim().isNotEmpty == true
                        ? widget.checklist.description!
                        : 'No description',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  if (_items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 80),
                      child: Center(child: Text('No checklist items yet')),
                    )
                  else
                    ..._items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              child: Text(item.orderIndex.toString()),
                            ),
                            title: Text(item.itemText),
                            subtitle: Text('Order: ${item.orderIndex}'),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _openItemForm(item: item);
                                } else if (value == 'delete') {
                                  _deleteItem(item);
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
                    ),
                ],
              ),
            ),
    );
  }
}
