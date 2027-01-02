import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/widgets/app_error_banner.dart';
import 'package:bloompath/widgets/app_state_variant.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'feedback_test_helpers.dart';

void main() {
  const sampleMessages = <AppStateVariant, String>{
    AppStateVariant.empty: 'No pathways added yet. Pick a template to begin.',
    AppStateVariant.offline: 'You’re offline. Check your connection.',
    AppStateVariant.quotaExceeded:
        'AI limit reached. Explore curated templates instead.',
    AppStateVariant.error: 'We couldn’t load this page. Please try again.',
  };

  const expectedIcons = <AppStateVariant, IconData>{
    AppStateVariant.empty: Icons.spa_outlined,
    AppStateVariant.offline: Icons.wifi_off_rounded,
    AppStateVariant.quotaExceeded: Icons.hourglass_bottom_rounded,
    AppStateVariant.error: Icons.error_outline_rounded,
  };

  group('AppErrorBanner variants and action combinations', () {
    for (final variant in AppStateVariant.values) {
      testWidgets('renders ${variant.name} icon and message', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: AppErrorBanner(
              variant: variant,
              message: sampleMessages[variant]!,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(sampleMessages[variant]!), findsOneWidget);
        expect(find.byIcon(expectedIcons[variant]!), findsOneWidget);
        expect(
          find.byKey(const Key('app_error_banner_retry_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('app_error_banner_dismiss_button')),
          findsNothing,
        );
        expect(find.byTooltip('Dismiss'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('supports retry only', (WidgetTester tester) async {
      var retryTaps = 0;

      await tester.pumpWidget(
        buildFeedbackHost(
          theme: AppTheme.light,
          child: AppErrorBanner(
            variant: AppStateVariant.error,
            message: sampleMessages[AppStateVariant.error]!,
            onRetry: () => retryTaps++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final retryButton = find.byKey(
        const Key('app_error_banner_retry_button'),
      );
      expect(retryButton, findsOneWidget);
      expect(
        find.byKey(const Key('app_error_banner_dismiss_button')),
        findsNothing,
      );
      expect(find.byTooltip('Dismiss'), findsNothing);

      final size = tester.getSize(retryButton);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));

      await tester.tap(retryButton);
      await tester.pump();
      expect(retryTaps, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('supports dismiss only', (WidgetTester tester) async {
      var dismissTaps = 0;

      await tester.pumpWidget(
        buildFeedbackHost(
          theme: AppTheme.light,
          child: AppErrorBanner(
            variant: AppStateVariant.offline,
            message: sampleMessages[AppStateVariant.offline]!,
            onDismiss: () => dismissTaps++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dismissButton = find.byKey(
        const Key('app_error_banner_dismiss_button'),
      );
      expect(
        find.byKey(const Key('app_error_banner_retry_button')),
        findsNothing,
      );
      expect(dismissButton, findsOneWidget);
      expect(find.byTooltip('Dismiss'), findsOneWidget);

      final size = tester.getSize(dismissButton);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));

      await tester.tap(dismissButton);
      await tester.pump();
      expect(dismissTaps, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('supports both actions with isolated callbacks', (
      WidgetTester tester,
    ) async {
      var retryTaps = 0;
      var dismissTaps = 0;

      await tester.pumpWidget(
        buildFeedbackHost(
          theme: AppTheme.dark,
          child: AppErrorBanner(
            variant: AppStateVariant.quotaExceeded,
            message: sampleMessages[AppStateVariant.quotaExceeded]!,
            onRetry: () => retryTaps++,
            onDismiss: () => dismissTaps++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('app_error_banner_retry_button')));
      await tester.pump();
      expect(retryTaps, 1);
      expect(dismissTaps, 0);

      await tester.tap(
        find.byKey(const Key('app_error_banner_dismiss_button')),
      );
      await tester.pump();
      expect(retryTaps, 1);
      expect(dismissTaps, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('AppErrorBanner stateful parent recovery and rebuilds', () {
    testWidgets(
      'first retry fails with updated message, second retry loads content',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const _RecoveryTestHost()),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('You’re offline. Check your connection.'),
          findsOneWidget,
        );
        expect(find.text('Pathways loaded'), findsNothing);

        await tester.tap(
          find.byKey(const Key('app_error_banner_retry_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Still offline. Please try again in a moment.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('app_error_banner_retry_button')),
          findsOneWidget,
        );
        expect(find.text('Pathways loaded'), findsNothing);

        await tester.tap(
          find.byKey(const Key('app_error_banner_retry_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorBanner), findsNothing);
        expect(find.text('Pathways loaded'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('dismiss removes only the banner and keeps content usable', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const _RecoveryTestHost()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorBanner), findsOneWidget);
      expect(find.text('Content taps: 0'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('app_error_banner_dismiss_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorBanner), findsNothing);
      await tester.tap(find.byKey(const Key('surrounding_action')));
      await tester.pump();
      expect(find.text('Content taps: 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'updates in place from offline to quotaExceeded and removes Retry when callback clears',
      (WidgetTester tester) async {
        var offlineRetries = 0;

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: AppErrorBanner(
              variant: AppStateVariant.offline,
              message: 'You’re offline. Check your connection.',
              onRetry: () => offlineRetries++,
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
        expect(
          find.byKey(const Key('app_error_banner_retry_button')),
          findsOneWidget,
        );

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.dark,
            child: AppErrorBanner(
              variant: AppStateVariant.quotaExceeded,
              message: 'AI limit reached. Explore curated templates.',
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.wifi_off_rounded), findsNothing);
        expect(
          find.text('You’re offline. Check your connection.'),
          findsNothing,
        );
        expect(
          find.byKey(const Key('app_error_banner_retry_button')),
          findsNothing,
        );
        expect(find.byIcon(Icons.hourglass_bottom_rounded), findsOneWidget);
        expect(
          find.text('AI limit reached. Explore curated templates.'),
          findsOneWidget,
        );
        expect(offlineRetries, 0);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AppErrorBanner responsive layout and semantics', () {
    testWidgets(
      'wraps retry below message at 360px and places retry inline when space permits',
      (WidgetTester tester) async {
        configureFeedbackView(tester, const Size(360, 844));
        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: AppErrorBanner(
              variant: AppStateVariant.offline,
              message: sampleMessages[AppStateVariant.offline]!,
              onRetry: () {},
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final compactMessageRect = tester.getRect(
          find.text(sampleMessages[AppStateVariant.offline]!),
        );
        final compactRetryRect = tester.getRect(
          find.byKey(const Key('app_error_banner_retry_button')),
        );
        expect(
          compactRetryRect.top,
          greaterThanOrEqualTo(compactMessageRect.bottom - 1),
        );

        // Under Ahem test font metrics (14px/char), 840px leaves room inline.
        configureFeedbackView(tester, const Size(840, 844));
        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: AppErrorBanner(
              variant: AppStateVariant.offline,
              message: sampleMessages[AppStateVariant.offline]!,
              onRetry: () {},
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final wideMessageRect = tester.getRect(
          find.text(sampleMessages[AppStateVariant.offline]!),
        );
        final wideRetryRect = tester.getRect(
          find.byKey(const Key('app_error_banner_retry_button')),
        );
        expect(wideRetryRect.left, greaterThanOrEqualTo(wideMessageRect.right));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'wraps long retry label on 520px surface and handles RTL layout cleanly',
      (WidgetTester tester) async {
        configureFeedbackView(tester, const Size(520, 844));
        const longRetry = 'Try loading your wellness pathways again';
        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: AppErrorBanner(
              variant: AppStateVariant.error,
              message: sampleMessages[AppStateVariant.error]!,
              retryLabel: longRetry,
              onRetry: () {},
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final messageRect = tester.getRect(
          find.text(sampleMessages[AppStateVariant.error]!),
        );
        final retryRect = tester.getRect(
          find.byKey(const Key('app_error_banner_retry_button')),
        );
        expect(retryRect.top, greaterThanOrEqualTo(messageRect.bottom - 1));
        expect(retryRect.right, lessThanOrEqualTo(520));
        expect(tester.takeException(), isNull);

        configureFeedbackView(tester, const Size(360, 844));
        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.dark,
            textDirection: TextDirection.rtl,
            child: AppErrorBanner(
              variant: AppStateVariant.offline,
              message: sampleMessages[AppStateVariant.offline]!,
              onRetry: () {},
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final rtlBannerRect = tester.getRect(find.byType(AppErrorBanner));
        expect(rtlBannerRect.left, greaterThanOrEqualTo(0));
        expect(rtlBannerRect.right, lessThanOrEqualTo(360));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'long message and retry label remain readable and tappable at 360px and 1.3x',
      (WidgetTester tester) async {
        configureFeedbackView(tester, const Size(360, 844));
        var retryTaps = 0;
        const longMessage =
            'We couldn’t refresh your wellness pathways right now because the network connection timed out. Please try again.';

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            textScale: 1.3,
            scrollable: true,
            child: AppErrorBanner(
              variant: AppStateVariant.error,
              message: longMessage,
              retryLabel: 'Try loading pathways again',
              onRetry: () => retryTaps++,
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final bannerRect = tester.getRect(find.byType(AppErrorBanner));
        expect(bannerRect.left, greaterThanOrEqualTo(0));
        expect(bannerRect.right, lessThanOrEqualTo(360));
        expect(find.text(longMessage), findsOneWidget);

        final retryButton = find.byKey(
          const Key('app_error_banner_retry_button'),
        );
        await tester.ensureVisible(retryButton);
        await tester.pumpAndSettle();
        await tester.tap(retryButton);
        await tester.pump();
        expect(retryTaps, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'announces message via a single live region while keeping actions individually accessible',
      (WidgetTester tester) async {
        final semanticsHandle = tester.ensureSemantics();

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: AppErrorBanner(
              variant: AppStateVariant.offline,
              message: 'Offline message',
              onRetry: () {},
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.text('Offline message')),
          matchesSemantics(
            label: 'Offline message',
            isLiveRegion: true,
            textDirection: TextDirection.ltr,
          ),
        );

        final retrySemantics = tester.getSemantics(
          find.byKey(const Key('app_error_banner_retry_button')),
        );
        expect(retrySemantics.label, contains('Retry'));
        expect(retrySemantics.flagsCollection.isLiveRegion, isFalse);

        final dismissSemantics = tester.getSemantics(
          find.byKey(const Key('app_error_banner_dismiss_button')),
        );
        expect(dismissSemantics.tooltip, 'Dismiss');
        expect(dismissSemantics.flagsCollection.isLiveRegion, isFalse);

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: AppErrorBanner(
              variant: AppStateVariant.quotaExceeded,
              message: 'Quota reached message',
              onRetry: () {},
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.text('Quota reached message')),
          matchesSemantics(
            label: 'Quota reached message',
            isLiveRegion: true,
            textDirection: TextDirection.ltr,
          ),
        );

        var liveRegionCount = 0;
        void countLiveRegions(SemanticsNode node) {
          if (node.flagsCollection.isLiveRegion) liveRegionCount++;
          node.visitChildren((child) {
            countLiveRegions(child);
            return true;
          });
        }

        countLiveRegions(tester.getSemantics(find.byType(AppErrorBanner)));
        expect(liveRegionCount, 1);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          isFocusInside(tester, const Key('app_error_banner_retry_button')),
          isTrue,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          isFocusInside(tester, const Key('app_error_banner_dismiss_button')),
          isTrue,
        );

        semanticsHandle.dispose();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AppErrorBanner layout matrix (32 configurations)', () {
    for (final variant in AppStateVariant.values) {
      for (final size in feedbackSizes) {
        for (final brightness in Brightness.values) {
          final theme = brightness == Brightness.light
              ? AppTheme.light
              : AppTheme.dark;
          for (final scale in feedbackScales) {
            testWidgets(
              'renders ${variant.name} at ${size.width.toInt()}x${size.height.toInt()}, '
              '${brightness.name}, ${scale}x',
              (WidgetTester tester) async {
                configureFeedbackView(tester, size);
                var retryTaps = 0;
                var dismissTaps = 0;

                await tester.pumpWidget(
                  buildFeedbackHost(
                    theme: theme,
                    textScale: scale,
                    scrollable: true,
                    child: AppErrorBanner(
                      variant: variant,
                      message: sampleMessages[variant]!,
                      onRetry: () => retryTaps++,
                      onDismiss: () => dismissTaps++,
                    ),
                  ),
                );
                await tester.pumpAndSettle();

                final bannerRect = tester.getRect(find.byType(AppErrorBanner));
                expect(bannerRect.left, greaterThanOrEqualTo(0));
                expect(bannerRect.right, lessThanOrEqualTo(size.width));
                expect(bannerRect.top, greaterThanOrEqualTo(0));
                expect(bannerRect.bottom, lessThanOrEqualTo(size.height));

                final retry = find.byKey(
                  const Key('app_error_banner_retry_button'),
                );
                final retryRect = tester.getRect(retry);
                expect(retryRect.height, greaterThanOrEqualTo(48));
                expect(retryRect.bottom, lessThanOrEqualTo(size.height));

                await tester.tap(retry);
                await tester.pump();
                expect(retryTaps, 1);
                final dismiss = find.byTooltip('Dismiss');
                final dismissRect = tester.getRect(dismiss);
                expect(dismissRect.height, greaterThanOrEqualTo(48));
                expect(dismissRect.bottom, lessThanOrEqualTo(size.height));
                await tester.tap(dismiss);
                await tester.pump();
                expect(dismissTaps, 1);
                expect(tester.takeException(), isNull);
              },
            );
          }
        }
      }
    }
  });
}

class _RecoveryTestHost extends StatefulWidget {
  const _RecoveryTestHost();

  @override
  State<_RecoveryTestHost> createState() => _RecoveryTestHostState();
}

class _RecoveryTestHostState extends State<_RecoveryTestHost> {
  int _attempts = 0;
  bool _loaded = false;
  bool _showBanner = true;
  int _contentTaps = 0;

  void _handleRetry() {
    setState(() {
      _attempts++;
      if (_attempts >= 2) {
        _loaded = true;
        _showBanner = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final message = _attempts == 0
        ? 'You’re offline. Check your connection.'
        : 'Still offline. Please try again in a moment.';

    return Scaffold(
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          if (_showBanner) ...[
            AppErrorBanner(
              variant: AppStateVariant.offline,
              message: message,
              onRetry: _handleRetry,
              onDismiss: () => setState(() => _showBanner = false),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (_loaded) const Text('Pathways loaded'),
          FilledButton(
            key: const Key('surrounding_action'),
            onPressed: () => setState(() => _contentTaps++),
            child: Text('Content taps: $_contentTaps'),
          ),
        ],
      ),
    );
  }
}
