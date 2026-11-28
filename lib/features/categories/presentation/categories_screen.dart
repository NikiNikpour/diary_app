import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/diary_theme.dart';
import '../../../core/providers/diary_providers.dart';
import '../../../core/utils/persian.dart';
import '../../../shared/widgets/diary_widgets.dart';
import '../domain/category.dart';
import '../domain/category_options.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, DiaryCategory category) async {
    if (!await confirm(context, 'حذف دسته‌بندی',
      'خاطره‌های این دسته‌بندی حفظ می‌شوند و به بخش بدون دسته‌بندی منتقل خواهند شد.',
      action: 'حذف', destructive: true)) return;
    if (!context.mounted) return;
    try {
      await ref.read(categoryRepository).delete(category.id);
    } catch (_) {
      if (context.mounted) notify(context, errorMessage);
    }
  }

  void _edit(BuildContext context, CategoryRepository repository, [DiaryCategory? category]) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CategoryDialog(repository, category),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(categories);
    return Scaffold(
      appBar: AppBar(title: const Text('دسته‌بندی‌ها')),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        tooltip: 'افزودن دسته‌بندی',
        onPressed: () => _edit(context, ref.read(categoryRepository)),
        child: const Icon(Icons.add),
      ),
      body: state.when(
        loading: () => const LoadState(),
        error: (_, __) => ErrorState(retry: () => ref.invalidate(categories)),
        data: (items) => items.isEmpty
          ? const EmptyState(Icons.folder_outlined, 'دسته‌بندی‌ای وجود ندارد.')
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(gap, 8, gap, 88),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return Card(child: ListTile(
                  leading: CategoryIcon(item),
                  title: Text(item.name),
                  subtitle: Text('${digits(item.count)} خاطره'),
                  onTap: () => context.push('/category/${item.id}'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'مدیریت دسته‌بندی',
                    onSelected: (action) {
                      if (action == 'edit') {
                        _edit(context, ref.read(categoryRepository), item);
                      } else {
                        _delete(context, ref, item);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('ویرایش')),
                      PopupMenuItem(value: 'delete', child: Text('حذف')),
                    ],
                  ),
                ));
              },
            ),
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog(this.repository, this.initial);
  final CategoryRepository repository;
  final DiaryCategory? initial;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final _name = TextEditingController(text: widget.initial?.name);
  late String _color = widget.initial?.color ?? categoryColors.first;
  late String _icon = widget.initial?.icon ?? categoryIcons.first;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.save(_name.text, _color, _icon, id: widget.initial?.id);
      if (mounted) Navigator.pop(context);
    } on CategoryFailure catch (failure) {
      if (mounted) setState(() => _error = failure == CategoryFailure.duplicate
          ? 'این نام قبلاً ثبت شده است.'
          : 'نام معتبر دیگری وارد کنید.');
    } catch (_) {
      if (mounted) setState(() => _error = errorMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.initial == null ? 'دسته‌بندی تازه' : 'ویرایش دسته‌بندی'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            enabled: !_busy,
            controller: _name,
            decoration: InputDecoration(labelText: 'نام دسته‌بندی', errorText: _error),
          ),
          const SizedBox(height: gap),
          const Text('رنگ'),
          Wrap(spacing: 4, children: [
            for (final (index, color) in categoryColors.indexed)
              ChoiceChip(
                label: CircleAvatar(radius: 9, backgroundColor: Color(int.parse('FF$color', radix: 16))),
                selected: _color == color,
                tooltip: 'رنگ ${digits(index + 1)}',
                onSelected: _busy ? null : (_) => setState(() => _color = color),
              ),
          ]),
          const SizedBox(height: 8),
          const Text('نماد'),
          Wrap(spacing: 4, children: [
            for (final (index, icon) in categoryIcons.indexed)
              ChoiceChip(
                label: Icon(categoryGlyphs[icon]),
                selected: _icon == icon,
                tooltip: 'نماد ${digits(index + 1)}',
                onSelected: _busy ? null : (_) => setState(() => _icon = icon),
              ),
          ]),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('انصراف')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('ذخیره')),
      ],
    ),
  );
}
