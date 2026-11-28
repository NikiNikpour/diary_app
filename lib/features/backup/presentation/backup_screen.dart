import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/diary_theme.dart';
import '../../../core/providers/diary_providers.dart';
import '../../../shared/widgets/diary_widgets.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({required this.restore, super.key});
  final bool restore;
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  Future<void> _export({required bool share}) async {
    setState(() => _busy = true);
    try {
      final bytes = await ref.read(backupService).export();
      if (!mounted) return;
      if (share) {
        final box = context.findRenderObject() as RenderBox?;
        await SharePlus.instance.share(ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/zip')],
          fileNameOverrides: const ['diary_backup.zip'],
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ));
      } else {
        final saved = await FilePicker.platform.saveFile(
          dialogTitle: 'ذخیرهٔ نسخهٔ پشتیبان',
          fileName: 'diary_backup.zip',
          bytes: bytes,
        );
        if (mounted && saved != null) notify(context, 'نسخهٔ پشتیبان ذخیره شد.');
      }
    } catch (_) {
      if (mounted) notify(context, 'ساخت نسخهٔ پشتیبان ممکن نشد. وجود تصاویر و فضای خالی را بررسی کنید.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    var valid = false;
    try {
      final service = ref.read(backupService);
      final selected = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
        withData: false,
      );
      final path = selected?.files.single.path;
      if (!mounted || path == null) return;
      final snapshot = await service.inspect(File(path));
      valid = true;
      if (!mounted || !await confirm(
        context,
        'جایگزینی دفتر خاطره‌ها',
        'همهٔ خاطره‌ها، دسته‌بندی‌ها و تصاویر فعلی با محتوای این نسخه جایگزین می‌شوند. ادامه می‌دهید؟',
        action: 'بازگردانی',
        destructive: true,
      )) return;
      if (!mounted) return;
      await service.restore(snapshot);
      if (mounted) notify(context, 'نسخهٔ پشتیبان بازگردانی شد.');
    } catch (_) {
      if (mounted) notify(context, valid
        ? 'بازگردانی انجام نشد. خاطره‌های فعلی حفظ شدند.'
        : 'فایل پشتیبان نامعتبر، آسیب‌دیده یا ناسازگار است.');
    } finally {
      // Android's picker keeps imported copies in its cache.
      try {
        await FilePicker.platform.clearTemporaryFiles();
      } catch (_) {
        // Cleanup can be retried by the platform.
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: Text(widget.restore ? 'بازگردانی نسخه پشتیبان' : 'ایجاد نسخه پشتیبان')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(gap), children: [
          Icon(widget.restore ? Icons.restore : Icons.archive_outlined, size: 54, color: purple),
          const SizedBox(height: gap),
          Text(widget.restore
            ? 'فایل ZIP ساخته‌شده با دفتر خاطره‌ها را انتخاب کنید. قبل از جایگزینی داده‌ها از شما تأیید گرفته می‌شود.'
            : 'فایل پشتیبان شامل خاطره‌ها و تصاویر خصوصی شماست و رمزنگاری نشده است. آن را در جای امن نگه دارید.'),
          const SizedBox(height: gap),
          if (widget.restore)
            FilledButton.icon(
              onPressed: _busy ? null : _restore,
              icon: const Icon(Icons.folder_open),
              label: const Text('انتخاب فایل پشتیبان'),
            )
          else ...[
            FilledButton.icon(
              onPressed: _busy ? null : () => _export(share: false),
              icon: const Icon(Icons.save_alt),
              label: const Text('ذخیرهٔ فایل ZIP'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _export(share: true),
              icon: const Icon(Icons.share_outlined),
              label: const Text('اشتراک‌گذاری فایل'),
            ),
          ],
          if (_busy) const LinearProgressIndicator(),
        ]),
      ),
    ),
  );
}
