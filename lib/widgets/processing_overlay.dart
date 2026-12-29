import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Tracks foreground user-initiated async operations so the app can display
/// a lightweight non-blocking processing circle whenever work is in progress.
class ProcessingController {
  static final ValueNotifier<int> activeCount = ValueNotifier<int>(0);

  static void begin() {
    activeCount.value = activeCount.value + 1;
  }

  static void end() {
    if (activeCount.value > 0) {
      activeCount.value = activeCount.value - 1;
    }
  }

  static Future<T> run<T>(Future<T> Function() action) async {
    begin();
    try {
      return await action();
    } finally {
      end();
    }
  }
}

/// Renders a subtle floating circular spinner at the top of the screen
/// whenever [ProcessingController.activeCount] is non-zero.
class ProcessingOverlay extends StatelessWidget {
  final Widget child;

  const ProcessingOverlay({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ValueListenableBuilder<int>(
                    valueListenable: ProcessingController.activeCount,
                    builder: (context, count, _) {
                      return AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        child: count > 0
                            ? Container(
                                key: const ValueKey('slps_processing_circle'),
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceWhite,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppTheme.greenDark.withValues(alpha: 0.25),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppTheme.ink.withValues(alpha: 0.14),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.all(9),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppTheme.greenDark,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
