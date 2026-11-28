import 'package:flutter/material.dart';

import '../../app/theme/diary_theme.dart';
import '../../core/storage/photo_store.dart';
import '../../features/categories/domain/category.dart';

const errorMessage = 'انجام عملیات ممکن نشد. دوباره تلاش کنید.';

void notify(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String action = 'تأیید',
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
          TextButton(
            style: destructive ? TextButton.styleFrom(foregroundColor: danger) : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ?? false;

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.title, {this.subtitle, this.action, super.key});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(icon, size: 56, color: purple),
          const SizedBox(height: gap),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (subtitle != null) Text(subtitle!, textAlign: TextAlign.center),
          if (action != null) Padding(padding: const EdgeInsets.only(top: gap), child: action),
        ],
      ),
    ),
  );
}

class LoadState extends StatelessWidget {
  const LoadState({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

class ErrorState extends StatelessWidget {
  const ErrorState({this.retry, super.key});
  final VoidCallback? retry;
  @override
  Widget build(BuildContext context) => EmptyState(
    Icons.error_outline,
    errorMessage,
    action: retry == null ? null : OutlinedButton(onPressed: retry, child: const Text('تلاش دوباره')),
  );
}

class PhotoView extends StatelessWidget {
  const PhotoView(this.store, this.name, {this.staged = false, this.width, this.fit = BoxFit.cover, super.key});
  final PhotoStore store;
  final String? name;
  final bool staged;
  final int? width;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: background,
      child: Center(child: Icon(Icons.image_outlined, color: purple)),
    );
    if (name == null) return placeholder;
    return Image.file(
      store.file(name!, staged: staged),
      fit: fit,
      cacheWidth: width,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

const categoryGlyphs = {
  'family': Icons.home_outlined,
  'travel': Icons.landscape_outlined,
  'friends': Icons.people_outline,
  'star': Icons.auto_awesome_outlined,
  'calendar': Icons.event_outlined,
  'book': Icons.menu_book_outlined,
};

class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.category, {super.key});
  final DiaryCategory category;

  @override
  Widget build(BuildContext context) {
    final color = Color(int.parse('FF${category.color}', radix: 16));
    return CircleAvatar(
      foregroundColor: color,
      backgroundColor: color.withValues(alpha: .12),
      child: Icon(categoryGlyphs[category.icon]),
    );
  }
}
