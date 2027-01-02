import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/widgets/app_error_banner.dart';

void main() {
  Widget wrap({
    required Widget child,
    required ThemeData theme,
    double width = 360,
    double height = 844,
    double textScale = 1.0,
  }) {
    return MaterialApp(
      theme: theme,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, height),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: SizedBox(
            width: width,
            height: height,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(padding: const EdgeInsets.all(16), child: child),
            ),
          ),
        ),
      ),
    );
  }

  group('AppErrorBanner content', () {
    testWidgets('shows the message and the matching icon for each tone', (
      tester,
    ) async {
      const expectedIcons = <AppErrorBannerTone, IconData>{
        AppErrorBannerTone.error: Icons.error_outline_rounded,
        AppErrorBannerTone.offline: Icons.cloud_off_rounded,
        AppErrorBannerTone.quotaExceeded: Icons.hourglass_bottom_rounded,
      };

      for (final entry in expectedIcons.entries) {
        await tester.pumpWidget(
          wrap(
            theme: AppTheme.light,
            child: AppErrorBanner(
              message: 'Could not load plans',
              tone: entry.key,
            ),
          ),
        );

        expect(find.text('Could not load plans'), findsOneWidget);
        expect(find.byIcon(entry.value), findsOneWidget);
      }
    });

    testWidgets('long messages wrap without clipping', (tester) async {
      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: const AppErrorBanner(
            message:
                'We could not reach the plan service, so your saved plans are '
                'shown from this device until the connection comes back.',
            tone: AppErrorBannerTone.offline,
          ),
        ),
      );

      final text = tester.widget<Text>(
        find.textContaining('We could not reach the plan service'),
      );
      expect(text.maxLines, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('AppErrorBanner actions', () {
    testWidgets('retry fires its callback when provided', (tester) async {
      var retries = 0;

      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: AppErrorBanner(
            message: 'Could not load plans',
            onRetry: () => retries++,
          ),
        ),
      );

      await tester.tap(find.text('Retry'));
      await tester.pump();

      expect(retries, 1);
    });

    testWidgets('retry and dismiss are hidden when their callbacks are null', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: const AppErrorBanner(message: 'Could not load plans'),
        ),
      );

      expect(find.text('Retry'), findsNothing);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
    });

    testWidgets('dismiss fires its callback when provided', (tester) async {
      var dismissals = 0;

      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: AppErrorBanner(
            message: 'Daily AI limit reached',
            tone: AppErrorBannerTone.quotaExceeded,
            onDismiss: () => dismissals++,
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();

      expect(dismissals, 1);
    });

    testWidgets('custom retry label is used', (tester) async {
      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: AppErrorBanner(
            message: 'You are offline',
            tone: AppErrorBannerTone.offline,
            retryLabel: 'Try again',
            onRetry: () {},
          ),
        ),
      );

      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });
  });

  group('AppErrorBanner layout', () {
    for (final theme in <String, ThemeData>{
      'light': AppTheme.light,
      'dark': AppTheme.dark,
    }.entries) {
      for (final width in <double>[360, 390]) {
        testWidgets(
          'has zero overflow at ${width}px in ${theme.key} mode with 1.3x text',
          (tester) async {
            await tester.pumpWidget(
              wrap(
                theme: theme.value,
                width: width,
                textScale: 1.3,
                child: AppErrorBanner(
                  message:
                      'We could not reach the plan service, so curated '
                      'templates are shown until you are back online.',
                  tone: AppErrorBannerTone.offline,
                  onRetry: () {},
                  onDismiss: () {},
                ),
              ),
            );

            expect(tester.takeException(), isNull);
            expect(find.text('Retry'), findsOneWidget);
          },
        );
      }
    }
  });
}
