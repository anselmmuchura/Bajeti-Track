import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error_text.dart';
import '../models/category.dart';
import '../models/household.dart';
import '../models/tx_type.dart';
import '../providers.dart';
import '../services/default_data.dart';

/// Create, rename and delete categories and subcategories
/// (expense and income lists are separate).
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key, required this.household});

  final Household household;

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  String get _hid => widget.household.id;
  TxType get _currentType => _tabs.index == 0 ? TxType.expense : TxType.income;

  @override
  void initState() {
    super.initState();
    // Rebuild so the floating button label matches the tab.
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _add(
    List<Category> all, {
    Category? parent,
    TxType? type,
  }) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(
        title: parent == null ? 'New category' : 'New subcategory of ${parent.name}',
      ),
    );
    if (name == null) return;
    final ledger = ref.read(ledgerServiceProvider);
    final txType = parent?.type ?? type ?? _currentType;
    final topCount =
        all.where((c) => c.type == txType && c.parentId == null).length;
    await _run(
      () => ledger.saveCategory(
        _hid,
        name: name,
        type: txType,
        parentId: parent?.id,
        colorValue: parent?.colorValue ?? ledger.nextColor(topCount),
      ),
    );
  }

  Future<void> _rename(Category c) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(title: 'Rename', initial: c.name),
    );
    if (name == null) return;
    await _run(
      () => ref.read(ledgerServiceProvider).saveCategory(
            _hid,
            id: c.id,
            name: name,
            type: c.type,
            parentId: c.parentId,
            colorValue: c.colorValue,
          ),
    );
  }

  Future<void> _delete(Category c, List<Category> all) async {
    final subs = all.where((x) => x.parentId == c.id).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${c.name}"?'),
        content: Text(
          '${subs > 0 ? 'Its $subs subcategories will be deleted too. ' : ''}'
          'Existing transactions keep their amounts and show as '
          '"Uncategorized".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () => ref.read(ledgerServiceProvider).deleteCategory(_hid, c, all),
    );
  }

  Widget _list(List<Category> all, TxType type) {
    final ofType = all.where((c) => c.type == type).toList();
    final parents = ofType.where((c) => c.parentId == null).toList();

    if (all.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('No categories yet.'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _run(
                  () => seedDefaultCategories(ref.read(firestoreProvider), _hid),
                ),
                child: const Text('Add default categories'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        for (final p in parents) ...[
          _row(p, all, isSub: false),
          for (final child in ofType.where((c) => c.parentId == p.id))
            _row(child, all, isSub: true),
        ],
      ],
    );
  }

  Widget _row(Category c, List<Category> all, {required bool isSub}) {
    return ListTile(
      contentPadding: EdgeInsets.only(left: isSub ? 56 : 16, right: 8),
      leading: CircleAvatar(
        radius: isSub ? 12 : 18,
        backgroundColor: Color(c.colorValue),
        foregroundColor: Colors.white,
        child: Text(
          c.name.isNotEmpty ? c.name[0].toUpperCase() : '?',
          style: TextStyle(fontSize: isSub ? 11 : 14),
        ),
      ),
      title: Text(c.name),
      trailing: PopupMenuButton<String>(
        onSelected: (v) {
          switch (v) {
            case 'rename':
              _rename(c);
            case 'sub':
              _add(all, parent: c);
            case 'delete':
              _delete(c, all);
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'rename', child: Text('Rename')),
          if (!isSub)
            const PopupMenuItem(value: 'sub', child: Text('Add subcategory')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider(_hid));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [Tab(text: 'Expense'), Tab(text: 'Income')],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(categories.dataOrNull ?? const <Category>[]),
        icon: const Icon(Icons.add),
        label: Text(_currentType == TxType.expense ? 'Expense category' : 'Income category'),
      ),
      body: categories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
        data: (all) => TabBarView(
          controller: _tabs,
          children: [
            _list(all, TxType.expense),
            _list(all, TxType.income),
          ],
        ),
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, this.initial = ''});

  final String title;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 60,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Name'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
