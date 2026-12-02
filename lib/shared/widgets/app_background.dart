import 'package:flutter/material.dart';

import '../../app/theme/diary_theme.dart';

const appBackgroundAsset = 'assets/images/app_background.webp';

/// Shared backdrop for internal routes and the entire tab shell.
class AppBackground extends StatelessWidget {
  const AppBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(
          child: ColoredBox(
            color: background,
            child: Image(
              image: AssetImage(appBackgroundAsset),
              fit: BoxFit.cover,
              alignment: Alignment.center,
              excludeFromSemantics: true,
            ),
          ),
        ),
        Theme(
          data: theme.copyWith(
            scaffoldBackgroundColor: Colors.transparent,
            appBarTheme: theme.appBarTheme.copyWith(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
            ),
          ),
          child: child,
        ),
      ],
    );
  }
}
