import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/diary_theme.dart';
import '../../../core/providers/diary_providers.dart';
import '../../../shared/widgets/diary_widgets.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({required this.onComplete, super.key});
  final VoidCallback onComplete;
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await ref.read(preferences).completeOnboarding();
      if (mounted) widget.onComplete();
    } catch (_) {
      if (mounted) notify(context, errorMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [surface, background, Color(0xFFD8B9EB)],
          ),
        )),
        Image.asset('assets/images/welcome_background.png', fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        SafeArea(
          child: LayoutBuilder(builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    const SizedBox(height: 48),
                    const Icon(Icons.draw_outlined, size: 48, color: purple),
                    const SizedBox(height: gap),
                    Text(diaryTitle, textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        color: darkPurple, fontWeight: FontWeight.bold,
                      )),
                    const SizedBox(height: 8),
                    const Text('جایی برای ثبت لحظه‌های ارزشمند زندگی...', textAlign: TextAlign.center),
                    const Spacer(),
                    const SizedBox(height: 24),
                    FilledButton(onPressed: _busy ? null : _start, child: const Text('شروع ثبت خاطره')),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          )),
        ),
      ],
    ),
  );
}
