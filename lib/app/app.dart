import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';

import '../features/security/data/pin_service.dart';
import '../features/security/presentation/pin_widgets.dart';
import 'router/diary_router.dart';
import 'theme/diary_theme.dart';

class DiaryApp extends StatefulWidget {
  const DiaryApp({required this.gate, required this.pin, super.key});
  final DiaryGate gate;
  final PinService pin;

  @override
  State<DiaryApp> createState() => _DiaryAppState();
}

class _DiaryAppState extends State<DiaryApp> with WidgetsBindingObserver {
  late final GoRouter _router = createRouter(widget.gate, widget.pin);
  late final _back = _DiaryBackDispatcher(widget.gate);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) FocusManager.instance.primaryFocus?.unfocus();
    widget.gate.lifecycle(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: diaryTitle,
    debugShowCheckedModeBanner: false,
    locale: const Locale('fa', 'IR'),
    supportedLocales: const [Locale('fa', 'IR')],
    localizationsDelegates: const [
      PersianMaterialLocalizations.delegate,
      PersianCupertinoLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    theme: diaryTheme(),
    routeInformationProvider: _router.routeInformationProvider,
    routeInformationParser: _router.routeInformationParser,
    routerDelegate: _router.routerDelegate,
    backButtonDispatcher: _back,
    builder: (_, child) => AnimatedBuilder(
      animation: widget.gate,
      builder: (_, __) {
        final gate = widget.gate;
        final hidden = gate.obscured || gate.sessionLocked;
        return Stack(fit: StackFit.expand, children: [
          Offstage(
            offstage: hidden,
            child: ExcludeFocus(excluding: hidden, child: child!),
          ),
          if (gate.sessionLocked)
            Offstage(
              offstage: gate.obscured,
              child: LockScreen(service: widget.pin, onUnlock: gate.unlock),
            ),
          if (gate.obscured) const ColoredBox(color: background),
        ]);
      },
    ),
  );
}

class _DiaryBackDispatcher extends RootBackButtonDispatcher {
  _DiaryBackDispatcher(this.gate);
  final DiaryGate gate;

  @override
  Future<bool> didPopRoute() async {
    if (gate.sessionLocked || gate.obscured) return true;
    return super.didPopRoute();
  }
}
