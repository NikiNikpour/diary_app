import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/diary_theme.dart';
import '../../../core/providers/diary_providers.dart';
import '../../../core/utils/persian.dart';
import '../../../shared/widgets/diary_widgets.dart';
import '../domain/memory.dart';

class MemoryListScreen extends ConsumerStatefulWidget {
  const MemoryListScreen({this.category, super.key});
  final int? category;
  @override
  ConsumerState<MemoryListScreen> createState() => _MemoryListState();
}

class _MemoryListState extends ConsumerState<MemoryListScreen> {
  MemoryScope _scope = MemoryScope.all;
  int? _category;
  bool _searching = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(categories).valueOrNull ?? [];
    final scope = widget.category == null ? _scope : MemoryScope.category;
    final category = widget.category ?? _category;
    final filter = (scope: scope, category: category, query: _query);
    final results = ref.watch(memories(filter));
    final store = ref.watch(photoStore);
    final name = options.where((option) => option.id == widget.category).firstOrNull?.name;
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(hintText: 'جست‌وجوی خاطره'),
                onChanged: (value) => setState(() => _query = value),
              )
            : Text(name ?? diaryTitle),
        actions: [
          IconButton(
            tooltip: _searching ? 'بستن جست‌وجو' : 'جست‌وجو',
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              _query = '';
            }),
          ),
          if (widget.category == null)
            PopupMenuButton<(MemoryScope, int?)>(
              tooltip: 'فیلتر خاطره‌ها',
              icon: const Icon(Icons.filter_list),
              onSelected: (value) => setState(() {
                _scope = value.$1;
                _category = value.$2;
              }),
              itemBuilder: (_) => [
                const PopupMenuItem(value: (MemoryScope.all, null), child: Text('همه خاطره‌ها')),
                const PopupMenuItem(value: (MemoryScope.favorite, null), child: Text('خاطره‌های ویژه')),
                const PopupMenuItem(value: (MemoryScope.uncategorized, null), child: Text('بدون دسته‌بندی')),
                for (final option in options)
                  PopupMenuItem(value: (MemoryScope.category, option.id), child: Text(option.name)),
              ],
            ),
        ],
        bottom: widget.category != null || _scope == MemoryScope.all ? null : PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: InputChip(
            label: Text(switch (_scope) {
              MemoryScope.favorite => 'خاطره‌های ویژه',
              MemoryScope.uncategorized => 'بدون دسته‌بندی',
              _ => options.where((option) => option.id == category).firstOrNull?.name ?? 'دسته‌بندی',
            }),
            onDeleted: () => setState(() {
              _scope = MemoryScope.all;
              _category = null;
            }),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        // This screen is used both in the tab shell and on category routes.
        heroTag: null,
        tooltip: 'افزودن خاطره',
        onPressed: () => context.push('/new${widget.category == null ? '' : '?category=${widget.category}'}'),
        child: const Icon(Icons.add),
      ),
      body: results.when(
        loading: () => const LoadState(),
        error: (_, __) => ErrorState(retry: () => ref.invalidate(memories(filter))),
        data: (items) {
          if (items.isEmpty) {
            if (scope != MemoryScope.all || _query.trim().isNotEmpty) {
              return const EmptyState(Icons.search_off, 'خاطره‌ای پیدا نشد.');
            }
            return const EmptyState(
              Icons.auto_stories_outlined,
              'هنوز خاطره‌ای ثبت نکرده‌اید.',
              subtitle: 'اولین خاطره‌تان را ثبت کنید.',
            );
          }
          return ListView.builder(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(gap, 8, gap, 88),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(10),
                  leading: SizedBox(
                    width: 52,
                    height: 52,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: PhotoView(store, item.photos.firstOrNull, width: 180),
                    ),
                  ),
                  title: Text(
                    item.title,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(jalaliDate(item.date)),
                  trailing: item.favorite
                      ? const Icon(Icons.favorite, color: purple, semanticLabel: 'ویژه')
                      : null,
                  onTap: () => context.push('/memory/${item.id}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
