import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/diary_theme.dart';
import '../../../core/providers/diary_providers.dart';
import '../../security/presentation/pin_widgets.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({required this.enabled, required this.onLockChanged, super.key});
  final bool enabled;
  final ValueChanged<bool> onLockChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('تنظیمات')),
    body: SafeArea(child: ListView(
      padding: const EdgeInsets.all(gap),
      children: [
        Card(child: Column(children: [
          ListTile(
            leading: const Icon(Icons.lock_outline, color: purple),
            title: const Text('رمز ورود'),
            subtitle: Text(enabled ? 'فعال' : 'غیرفعال'),
            onTap: () => showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (_) => PinSettings(ref.read(pinService), enabled, onLockChanged),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.archive_outlined, color: purple),
            title: const Text('ایجاد نسخه پشتیبان'),
            onTap: () => context.push('/backup'),
          ),
          ListTile(
            leading: const Icon(Icons.restore, color: purple),
            title: const Text('بازگردانی نسخه پشتیبان'),
            onTap: () => context.push('/restore'),
          ),
        ])),
        const SizedBox(height: gap),
        Card(child: Column(children: [
          ListTile(
            leading: const Icon(Icons.help_outline, color: purple),
            title: const Text('راهنمای برنامه'),
            onTap: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                scrollable: true,
                title: const Text('راهنمای برنامه'),
                content: const Text('با دکمهٔ افزودن، خاطره‌ای با تاریخ شمسی و چند تصویر ثبت کنید. '
                    'می‌توانید خاطره‌ها را جست‌وجو کنید یا با دسته‌بندی و وضعیت ویژه فیلتر کنید. '
                    'برای انتقال به دستگاه دیگر، از تنظیمات نسخهٔ پشتیبان بسازید.'),
                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('بستن'))],
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline, color: purple),
            title: const Text('درباره برنامه'),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: diaryTitle,
              applicationVersion: '۱٫۰٫۰',
              applicationIcon: const Icon(Icons.auto_stories_outlined, color: purple),
              children: const [Text('دفتر شخصی خاطره‌ها و عکس‌ها با ذخیره‌سازی روی دستگاه.')],
            ),
          ),
        ])),
      ],
    )),
  );
}
