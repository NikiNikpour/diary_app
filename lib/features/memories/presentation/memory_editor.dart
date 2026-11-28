import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';

import '../../../app/theme/diary_theme.dart';
import '../../../core/providers/diary_providers.dart';
import '../../../core/storage/photo_store.dart';
import '../../../core/utils/persian.dart';
import '../../../shared/widgets/diary_widgets.dart';
import '../domain/memory.dart';

class MemoryEditor extends ConsumerWidget {
  const MemoryEditor({this.id, this.category, super.key});
  final int? id, category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == null) return _MemoryForm(category: category);
    return ref.watch(memory(id!)).when(
      data: (item) => item == null
          ? Scaffold(appBar: AppBar(), body: const EmptyState(Icons.search_off, 'خاطره پیدا نشد.'))
          : _MemoryForm(key: ValueKey(id), initial: item),
      loading: () => Scaffold(appBar: AppBar(), body: const LoadState()),
      error: (_, __) => Scaffold(appBar: AppBar(), body: const ErrorState()),
    );
  }
}

class _MemoryForm extends ConsumerStatefulWidget {
  const _MemoryForm({this.initial, this.category, super.key});
  final DiaryMemory? initial;
  final int? category;

  @override
  ConsumerState<_MemoryForm> createState() => _MemoryFormState();
}

class _MemoryFormState extends ConsumerState<_MemoryForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _description = TextEditingController(text: widget.initial?.description);
  late String _date = widget.initial?.date ?? dateOnly(DateTime.now());
  late int? _category = widget.initial?.categoryId ?? widget.category;
  late bool _favorite = widget.initial?.favorite ?? false;
  late final _names = [...?widget.initial?.photos];
  late final PhotoStore _store;
  final _staged = <String>{};
  bool _dirty = false;
  bool _saving = false;
  bool _picking = false;
  bool _confirming = false;
  bool _allowPop = false;

  @override
  void initState() {
    super.initState();
    _store = ref.read(photoStore);
    if (widget.initial == null && Platform.isAndroid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _recover();
      });
    }
  }

  @override
  void dispose() {
    for (final name in _staged) {
      _store.remove(name, staged: true);
    }
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) => setState(() {
    _dirty = true;
    change();
  });

  Future<void> _recover() async {
    await _stageSelection(() async {
      final response = await ref.read(pickerProvider).retrieveLostData();
      if (response.exception != null) throw response.exception!;
      return response.files ?? [];
    });
  }

  Future<void> _pick() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('انتخاب از گالری'),
            onTap: () => Navigator.pop(context, ImageSource.gallery)),
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('گرفتن عکس'),
            onTap: () => Navigator.pop(context, ImageSource.camera)),
        ]),
      ),
    );
    if (!mounted || source == null) return;
    await _stageSelection(() async {
      final picker = ref.read(pickerProvider);
      if (source == ImageSource.gallery) return picker.pickMultiImage();
      final photo = await picker.pickImage(source: source);
      return [if (photo != null) photo];
    });
  }

  Future<void> _stageSelection(Future<List<XFile>> Function() choose) async {
    if (_picking || _saving) return;
    setState(() => _picking = true);
    final added = <String>[];
    try {
      for (final photo in await choose()) {
        added.add(await _store.stage(File(photo.path)));
      }
      if (!mounted) {
        for (final name in added) {
          await _store.remove(name, staged: true);
        }
        return;
      }
      if (added.isNotEmpty) _change(() {
        _staged.addAll(added);
        _names.addAll(added);
      });
    } catch (_) {
      for (final name in added) {
        await _store.remove(name, staged: true);
      }
      if (mounted) notify(context, 'افزودن تصویر ممکن نشد. دسترسی و فضای خالی را بررسی کنید.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickDate() async {
    final selected = await showPersianDatePicker(
      context: context,
      initialDate: Jalali.fromDateTime(DateTime.parse('${_date}T00:00:00Z')),
      firstDate: Jalali.fromDateTime(DateTime.utc(1800)),
      lastDate: Jalali.fromDateTime(DateTime.utc(2200, 12, 31)),
    );
    if (mounted && selected != null) {
      final day = selected.toGregorian();
      _change(() => _date = dateOnly(DateTime.utc(day.year, day.month, day.day)));
    }
  }

  void _close() {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.pop();
    });
  }

  Future<void> _discard() async {
    if (_saving || _confirming) return;
    _confirming = true;
    final accepted = await confirm(context, 'خروج از ویرایش', 'تغییرات ذخیره نشده‌اند. خارج می‌شوید؟', action: 'خروج');
    _confirming = false;
    if (mounted && accepted) _close();
  }

  Future<void> _save(int? category) async {
    if (_saving || _picking || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(memoryRepository).save(MemoryDraft(
        title: _title.text,
        date: _date,
        categoryId: category,
        description: _description.text,
        favorite: _favorite,
        photos: List.of(_names),
      ), id: widget.initial?.id);
      if (mounted) _close();
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        notify(context, 'ذخیرهٔ خاطره ممکن نشد. فضای خالی دستگاه را بررسی کنید.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(categories);
    final options = state.valueOrNull ?? [];
    final category = state.hasValue && !options.any((item) => item.id == _category) ? null : _category;
    return PopScope(
      canPop: _allowPop || (!_dirty && !_saving),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _discard();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.initial == null ? 'خاطرهٔ تازه' : 'ویرایش خاطره')),
        body: SafeArea(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(gap),
              children: [
                TextFormField(
                  controller: _title,
                  enabled: !_saving,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'عنوان خاطره'),
                  validator: (value) => value == null || value.trim().isEmpty ? 'عنوان خاطره را وارد کنید.' : null,
                  onChanged: (_) => _change(() {}),
                ),
                const SizedBox(height: gap),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickDate,
                  icon: const Icon(Icons.event_outlined),
                  label: Text('تاریخ خاطره • ${jalaliDate(_date)}'),
                ),
                const SizedBox(height: gap),
                DropdownButtonFormField<int>(
                  value: options.any((item) => item.id == category) ? category : 0,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'دسته‌بندی'),
                  items: [
                    const DropdownMenuItem(value: 0, child: Text('بدون دسته‌بندی')),
                    for (final item in options)
                      DropdownMenuItem(value: item.id, child: Text(item.name, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: _saving || !state.hasValue ? null : (value) => _change(() => _category = value == 0 ? null : value),
                ),
                const SizedBox(height: gap),
                TextFormField(
                  controller: _description,
                  enabled: !_saving,
                  minLines: 4, maxLines: 12,
                  decoration: const InputDecoration(labelText: 'متن خاطره', alignLabelWithHint: true),
                  onChanged: (_) => _change(() {}),
                ),
                SwitchListTile(
                  title: const Text('خاطرهٔ ویژه'),
                  value: _favorite,
                  onChanged: _saving ? null : (value) => _change(() => _favorite = value),
                ),
                OutlinedButton.icon(
                  onPressed: _picking || _saving ? null : _pick,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(_picking ? 'در حال دریافت تصاویر…' : 'افزودن تصاویر'),
                ),
                if (_names.isNotEmpty)
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: _names.length,
                    onReorder: (from, to) {
                      if (!_saving) _change(() => _names.insert(to > from ? to - 1 : to, _names.removeAt(from)));
                    },
                    itemBuilder: (context, index) {
                      final name = _names[index];
                      return ListTile(
                        key: ValueKey(name),
                        leading: SizedBox(width: 50, height: 50,
                          child: PhotoView(_store, name, staged: _staged.contains(name), width: 160)),
                        title: Text('تصویر ${digits(index + 1)}'),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (!_saving)
                            ReorderableDragStartListener(index: index, child: const Icon(Icons.drag_handle, semanticLabel: 'تغییر ترتیب تصویر')),
                          IconButton(
                            tooltip: 'حذف تصویر',
                            icon: const Icon(Icons.close),
                            onPressed: _saving ? null : () {
                              _change(() => _names.remove(name));
                              if (_staged.remove(name)) _store.remove(name, staged: true);
                            },
                          ),
                        ]),
                      );
                    },
                  ),
                const SizedBox(height: gap),
                FilledButton(
                  onPressed: _saving || _picking ? null : () => _save(category),
                  child: Text(_saving ? 'در حال ذخیره…' : 'ذخیرهٔ خاطره'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
