import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/diary_theme.dart';
import '../../../core/providers/diary_providers.dart';
import '../../../core/utils/persian.dart';
import '../../../shared/widgets/diary_widgets.dart';
import '../domain/memory.dart';

class MemoryDetails extends ConsumerStatefulWidget {
  const MemoryDetails(this.id, {super.key});
  final int id;

  @override
  ConsumerState<MemoryDetails> createState() => _MemoryDetailsState();
}

class _MemoryDetailsState extends ConsumerState<MemoryDetails> {
  bool _busy = false;

  Future<void> _act({required bool delete}) async {
    setState(() => _busy = true);
    try {
      final repository = ref.read(memoryRepository);
      if (delete) {
        if (!await confirm(context, 'حذف خاطره', 'آیا از حذف این خاطره مطمئن هستید؟',
          action: 'حذف', destructive: true)) return;
        if (!mounted) return;
        await repository.delete(widget.id);
        if (mounted) context.pop();
      } else {
        await repository.toggleFavorite(widget.id);
      }
    } catch (_) {
      if (mounted) notify(context, errorMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(memory(widget.id));
    final options = ref.watch(categories).valueOrNull ?? [];
    final item = state.valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('خاطره'),
        actions: [
          if (item != null) ...[
            IconButton(
              tooltip: item.favorite ? 'حذف از خاطره‌های ویژه' : 'افزودن به خاطره‌های ویژه',
              icon: Icon(item.favorite ? Icons.favorite : Icons.favorite_border, color: purple),
              onPressed: _busy ? null : () => _act(delete: false),
            ),
            IconButton(
              tooltip: 'ویرایش',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _busy ? null : () => context.push('/memory/${widget.id}/edit'),
            ),
            IconButton(
              tooltip: 'حذف',
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : () => _act(delete: true),
            ),
          ],
        ],
      ),
      body: state.when(
        loading: () => const LoadState(),
        error: (_, __) => ErrorState(retry: () => ref.invalidate(memory(widget.id))),
        data: (item) => item == null
            ? const EmptyState(Icons.search_off, 'خاطره پیدا نشد.')
            : _MemoryContent(item, options.where((option) => option.id == item.categoryId).firstOrNull?.name),
      ),
    );
  }
}

class _MemoryContent extends ConsumerWidget {
  const _MemoryContent(this.item, this.category);
  final DiaryMemory item;
  final String? category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(photoStore);
    void open(int index) => context.push('/memory/${item.id}/photos/$index');
    return SafeArea(child: ListView(
      padding: const EdgeInsets.all(gap),
      children: [
        if (item.photos.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(gap),
            child: InkWell(
              onTap: () => open(0),
              child: AspectRatio(aspectRatio: 1.6, child: PhotoView(store, item.photos.first, width: 1200)),
            ),
          ),
        const SizedBox(height: gap),
        Text(
          item.title,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: Theme.of(context).textTheme.titleMedium?.fontWeight,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          Chip(
            avatar: const Icon(Icons.event_outlined),
            label: Text(jalaliDate(item.date), style: Theme.of(context).textTheme.titleSmall),
          ),
          Chip(label: Text(category ?? 'بدون دسته‌بندی')),
        ]),
        if (item.description.isNotEmpty) ...[
          const SizedBox(height: gap),
          SelectableText(item.description, style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.8)),
        ],
        if (item.photos.length > 1) ...[
          const SizedBox(height: gap),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var index = 1; index < item.photos.length; index++)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => open(index),
                  child: SizedBox(width: 88, height: 88, child: PhotoView(store, item.photos[index], width: 260)),
                ),
              ),
          ]),
        ],
      ],
    ));
  }
}

class PhotoViewer extends ConsumerWidget {
  const PhotoViewer(this.id, this.index, {super.key});
  final int id, index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(memory(id));
    final store = ref.watch(photoStore);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('تصاویر')),
      body: state.when(
        loading: () => const LoadState(),
        error: (_, __) => const ErrorState(),
        data: (item) => item == null || item.photos.isEmpty
          ? const EmptyState(Icons.image_not_supported_outlined, 'تصویر موجود نیست.')
          : _PhotoPages(photos: item.photos, index: index, photo: (name) =>
              PhotoView(store, name, fit: BoxFit.contain, width: 2400)),
      ),
    );
  }
}

class _PhotoPages extends StatefulWidget {
  const _PhotoPages({required this.photos, required this.index, required this.photo});
  final List<String> photos;
  final int index;
  final Widget Function(String) photo;

  @override
  State<_PhotoPages> createState() => _PhotoPagesState();
}

class _PhotoPagesState extends State<_PhotoPages> {
  late int _current = widget.index.clamp(0, widget.photos.length - 1).toInt();
  late final _pages = PageController(initialPage: _current);

  void _go(int index) {
    _pages.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: PageView.builder(
          controller: _pages,
          itemCount: widget.photos.length,
          onPageChanged: (index) => setState(() => _current = index),
          itemBuilder: (_, index) => InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(child: widget.photo(widget.photos[index])),
          ),
        ),
      ),
      if (widget.photos.length > 1)
        SafeArea(
          top: false,
          child: ColoredBox(
            color: surface,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'تصویر قبلی',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _current > 0 ? () => _go(_current - 1) : null,
                ),
                Text('${digits(_current + 1)} از ${digits(widget.photos.length)}'),
                IconButton(
                  tooltip: 'تصویر بعدی',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _current < widget.photos.length - 1
                      ? () => _go(_current + 1)
                      : null,
                ),
              ],
            ),
          ),
        ),
    ],
  );
}
