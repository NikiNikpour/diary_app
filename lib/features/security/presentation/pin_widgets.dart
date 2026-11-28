import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/diary_theme.dart';
import '../../../core/utils/persian.dart';
import '../../../shared/widgets/diary_widgets.dart';
import '../data/pin_service.dart';

String _ascii(String input) {
  return input.replaceAllMapped(RegExp('[۰-۹٠-٩]'), (match) {
    final code = match[0]!.codeUnitAt(0);
    return (code - (code >= 0x06F0 ? 0x06F0 : 0x0660)).toString();
  });
}

String pinError(PinService service) => service.remaining > Duration.zero
    ? 'تلاش‌های ناموفق زیاد است. تا ${digits(service.remaining.inSeconds + 1)} ثانیه صبر کنید.'
    : 'رمز ورود درست نیست.';

class PinField extends StatelessWidget {
  const PinField(this.controller, this.label, {this.enabled = true, this.submit, super.key});
  final TextEditingController controller;
  final String label;
  final bool enabled;
  final VoidCallback? submit;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    obscureText: true,
    keyboardType: TextInputType.number,
    textDirection: TextDirection.ltr,
    autocorrect: false,
    enableSuggestions: false,
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp('[0-9۰-۹٠-٩]')),
      LengthLimitingTextInputFormatter(8),
    ],
    onSubmitted: submit == null ? null : (_) => submit!(),
    decoration: InputDecoration(labelText: label),
  );
}

class LockScreen extends StatefulWidget {
  const LockScreen({
    required this.service,
    required this.onUnlock,
    this.initializationError = false,
    super.key,
  });
  final PinService service;
  final VoidCallback onUnlock;
  final bool initializationError;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy) return;
    final pin = _ascii(_pin.text);
    _pin.clear();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (await widget.service.verify(pin)) {
        if (mounted) widget.onUnlock();
      } else if (mounted) {
        setState(() => _error = pinError(widget.service));
      }
    } catch (_) {
      if (mounted) setState(() => _error = errorMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(children: [
          const Icon(Icons.lock_outline, size: 48, color: purple),
          const SizedBox(height: gap),
          Text(diaryTitle, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: gap),
          if (widget.initializationError)
            const Text('دسترسی به رمز ورود ممکن نشد. برنامه را دوباره باز کنید.')
          else ...[
            PinField(_pin, 'رمز ورود', enabled: !_busy, submit: _unlock),
            if (_error != null) Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: danger)),
            ),
            const SizedBox(height: gap),
            FilledButton(onPressed: _busy ? null : _unlock, child: const Text('ورود')),
          ],
        ]),
      ),
    ))),
  );
}

class PinSettings extends StatefulWidget {
  const PinSettings(this.service, this.enabled, this.onChanged, {super.key});
  final PinService service;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  State<PinSettings> createState() => _PinSettingsState();
}

class _PinSettingsState extends State<PinSettings> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _repeat = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save({bool disable = false}) async {
    final pin = _ascii(_new.text);
    if (!disable && (!PinService.validPin(pin) || pin != _ascii(_repeat.text))) {
      setState(() => _error = 'رمز ۴ تا ۸ رقمی و تکرار یکسان آن را وارد کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.enabled && !await widget.service.verify(_ascii(_old.text))) {
        if (mounted) {
          _old.clear();
          setState(() => _error = pinError(widget.service));
        }
        return;
      }
      if (disable) {
        await widget.service.disable();
      } else {
        await widget.service.set(pin);
      }
      widget.onChanged(!disable);
      if (mounted) Navigator.pop(context);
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
      title: const Text('رمز ورود'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('رمز فقط ورود به برنامه را قفل می‌کند. داده‌ها رمزنگاری نمی‌شوند. رمز فراموش‌شده بازیابی نمی‌شود.'),
        const SizedBox(height: gap),
        if (widget.enabled) ...[
          PinField(_old, 'رمز فعلی', enabled: !_busy),
          const SizedBox(height: 8),
        ],
        PinField(_new, 'رمز جدید', enabled: !_busy),
        const SizedBox(height: 8),
        PinField(_repeat, 'تکرار رمز جدید', enabled: !_busy),
        if (_error != null) Text(_error!, style: const TextStyle(color: danger)),
      ]),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('انصراف')),
        if (widget.enabled)
          TextButton(onPressed: _busy ? null : () => _save(disable: true), child: const Text('غیرفعال کردن')),
        FilledButton(onPressed: _busy ? null : () => _save(), child: const Text('ذخیره')),
      ],
    ),
  );
}
