import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/widgets/app_state_variant.dart';
import 'package:bloompath/widgets/empty_state_view.dart';
import 'package:bloompath/widgets/state_illustration.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'feedback_test_helpers.dart';

void main() {
  CustomPainter statePainter(WidgetTester tester) {
    final customPaint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(StateIllustration),
        matching: find.byType(CustomPaint),
      ),
    );
    return customPaint.painter!;
  }

  group('EmptyStateView presets and overrides', () {
    final expectedPresets =
        <AppStateVariant, ({String title, String subtitle, String primary})>{
          AppStateVariant.empty: (
            title: 'No pathways yet',
            subtitle: 'Pick a template to start your first pathway.',
            primary: 'Browse curated templates',
          ),
          AppStateVariant.offline: (
            title: 'You’re offline',
            subtitle: 'Check your connection and try again.',
            primary: 'Retry',
          ),
          AppStateVariant.quotaExceeded: (
            title: 'AI limit reached',
            subtitle: 'You can still explore curated templates.',
            primary: 'Browse curated templates',
          ),
          AppStateVariant.error: (
            title: 'Something went wrong',
            subtitle: 'We couldn’t load this page. Please try again.',
            primary: 'Retry',
          ),
        };

    for (final entry in expectedPresets.entries) {
      testWidgets('renders ${entry.key.name} preset with no stray text', (
        WidgetTester tester,
      ) async {
        var primaryTaps = 0;

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: EmptyStateView(
              variant: entry.key,
              onPrimary: () => primaryTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(entry.value.title), findsOneWidget);
        expect(find.text(entry.value.subtitle), findsOneWidget);
        expect(find.text(entry.value.primary), findsOneWidget);
        expect(
          find.byKey(const Key('empty_state_secondary_action')),
          findsNothing,
        );
        expect(find.byType(StateIllustration), findsOneWidget);
        expect(find.text('Error'), findsNothing);

        for (final other in expectedPresets.entries) {
          if (other.key == entry.key) continue;
          if (other.value.title != entry.value.title) {
            expect(find.text(other.value.title), findsNothing);
          }
          if (other.value.subtitle != entry.value.subtitle) {
            expect(find.text(other.value.subtitle), findsNothing);
          }
          if (other.value.primary != entry.value.primary) {
            expect(find.text(other.value.primary), findsNothing);
          }
        }

        final primaryButton = find.byKey(
          const Key('empty_state_primary_action'),
        );
        final primarySize = tester.getSize(primaryButton);
        expect(primarySize.width, greaterThanOrEqualTo(48));
        expect(primarySize.height, greaterThanOrEqualTo(48));

        await tester.tap(primaryButton);
        await tester.pump();
        expect(primaryTaps, 1);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
      'custom copy overrides defaults and isolates primary and secondary callbacks',
      (WidgetTester tester) async {
        var primaryTaps = 0;
        var secondaryTaps = 0;

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: EmptyStateView(
              variant: AppStateVariant.empty,
              title: 'No saved routines',
              subtitle: 'Choose a guided plan when you are ready.',
              primaryLabel: 'Explore templates',
              onPrimary: () => primaryTaps++,
              secondaryLabel: ' Go back ',
              onSecondary: () => secondaryTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('No pathways yet'), findsNothing);
        expect(
          find.text('Pick a template to start your first pathway.'),
          findsNothing,
        );
        expect(find.text('Browse curated templates'), findsNothing);

        expect(find.text('No saved routines'), findsOneWidget);
        expect(
          find.text('Choose a guided plan when you are ready.'),
          findsOneWidget,
        );
        expect(find.text('Explore templates'), findsOneWidget);
        expect(find.text('Go back'), findsOneWidget);

        await tester.tap(find.byKey(const Key('empty_state_primary_action')));
        await tester.pump();
        expect(primaryTaps, 1);
        expect(secondaryTaps, 0);

        await tester.tap(find.byKey(const Key('empty_state_secondary_action')));
        await tester.pump();
        expect(primaryTaps, 1);
        expect(secondaryTaps, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('omits subtitle cleanly when overridden with empty string', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        buildFeedbackHost(
          theme: AppTheme.light,
          child: EmptyStateView(
            variant: AppStateVariant.offline,
            subtitle: '',
            onPrimary: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('You’re offline'), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('omits secondary button for empty or whitespace-only labels', (
      WidgetTester tester,
    ) async {
      for (final blankLabel in const ['', '   ']) {
        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: EmptyStateView(
              variant: AppStateVariant.empty,
              onPrimary: () {},
              secondaryLabel: blankLabel,
              onSecondary: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('empty_state_secondary_action')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      }
    });

    test('asserts secondaryLabel and onSecondary are paired', () {
      expect(
        () => EmptyStateView(
          variant: AppStateVariant.empty,
          onPrimary: () {},
          secondaryLabel: ' Go back ',
        ),
        throwsAssertionError,
      );
      expect(
        () => EmptyStateView(
          variant: AppStateVariant.empty,
          onPrimary: () {},
          onSecondary: () {},
        ),
        throwsAssertionError,
      );
    });
  });

  group('EmptyStateView state updates and repainting', () {
    testWidgets(
      'rebuilds in place from offline to quotaExceeded, removes secondary action, and repaints',
      (WidgetTester tester) async {
        var offlineTaps = 0;
        var quotaTaps = 0;
        var backTaps = 0;

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: EmptyStateView(
              variant: AppStateVariant.offline,
              onPrimary: () => offlineTaps++,
              secondaryLabel: ' Go back ',
              onSecondary: () => backTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final offlinePainter = statePainter(tester);
        expect(offlinePainter.shouldRepaint(offlinePainter), isFalse);
        expect(find.text('You’re offline'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Go back'), findsOneWidget);

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: EmptyStateView(
              variant: AppStateVariant.quotaExceeded,
              onPrimary: () => quotaTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final quotaPainter = statePainter(tester);
        expect(quotaPainter.shouldRepaint(offlinePainter), isTrue);

        expect(find.text('You’re offline'), findsNothing);
        expect(find.text('Retry'), findsNothing);
        expect(find.text('Go back'), findsNothing);
        expect(find.text('AI limit reached'), findsOneWidget);
        expect(find.text('Browse curated templates'), findsOneWidget);

        await tester.tap(find.byKey(const Key('empty_state_primary_action')));
        await tester.pump();
        expect(offlineTaps, 0);
        expect(quotaTaps, 1);
        expect(backTaps, 0);

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.dark,
            child: EmptyStateView(
              variant: AppStateVariant.quotaExceeded,
              onPrimary: () => quotaTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final darkQuotaPainter = statePainter(tester);
        expect(darkQuotaPainter.shouldRepaint(quotaPainter), isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('EmptyStateView accessibility and host constraints', () {
    testWidgets(
      'marks title as heading, excludes decorative art, and orders focus cleanly',
      (WidgetTester tester) async {
        final semanticsHandle = tester.ensureSemantics();

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.light,
            child: EmptyStateView(
              variant: AppStateVariant.error,
              onPrimary: () {},
              secondaryLabel: ' Go back ',
              onSecondary: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.text('Something went wrong')),
          matchesSemantics(
            label: 'Something went wrong',
            isHeader: true,
            textDirection: TextDirection.ltr,
          ),
        );

        // ExcludeSemantics ensures StateIllustration emits no semantics node.
        expect(
          tester
              .widget<ExcludeSemantics>(
                find.descendant(
                  of: find.byType(StateIllustration),
                  matching: find.byType(ExcludeSemantics),
                ),
              )
              .excluding,
          isTrue,
        );
        final cardLabels = <String>{};
        void visitSemantics(SemanticsNode node) {
          if (node.label.isNotEmpty) cardLabels.add(node.label);
          node.visitChildren((child) {
            visitSemantics(child);
            return true;
          });
        }

        visitSemantics(tester.getSemantics(find.byType(EmptyStateView)));
        expect(cardLabels, {
          'Something went wrong',
          'We couldn’t load this page. Please try again.',
          'Retry',
          'Go back',
        });

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          isFocusInside(tester, const Key('empty_state_primary_action')),
          isTrue,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          isFocusInside(tester, const Key('empty_state_secondary_action')),
          isTrue,
        );

        semanticsHandle.dispose();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'handles long copy and scrollable parent at 360px and 1.3x text scale',
      (WidgetTester tester) async {
        configureFeedbackView(tester, const Size(360, 844));
        var secondaryTaps = 0;

        await tester.pumpWidget(
          buildFeedbackHost(
            theme: AppTheme.dark,
            textScale: 1.3,
            scrollable: true,
            child: EmptyStateView(
              variant: AppStateVariant.quotaExceeded,
              title:
                  'Your daily personalized AI pathway generation limit has been reached',
              subtitle:
                  'You can still browse curated wellness templates or return later to create another tailored plan.',
              primaryLabel: 'Browse all curated wellness templates now',
              onPrimary: () {},
              secondaryLabel: 'Return to previous screen and keep browsing',
              onSecondary: () => secondaryTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final cardRect = tester.getRect(find.byType(EmptyStateView));
        expect(cardRect.left, greaterThanOrEqualTo(0));
        expect(cardRect.right, lessThanOrEqualTo(360));
        expect(cardRect.width, closeTo(328, 0.1));

        final secondary = find.byKey(const Key('empty_state_secondary_action'));
        await tester.ensureVisible(secondary);
        await tester.pumpAndSettle();
        final secondaryRect = tester.getRect(secondary);
        expect(secondaryRect.height, greaterThanOrEqualTo(48));
        expect(secondaryRect.right, lessThanOrEqualTo(360));

        await tester.tap(secondary);
        await tester.pump();
        expect(secondaryTaps, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('EmptyStateView layout matrix (32 configurations)', () {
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
                var primaryTaps = 0;
                var secondaryTaps = 0;

                await tester.pumpWidget(
                  buildFeedbackHost(
                    theme: theme,
                    textScale: scale,
                    scrollable: true,
                    child: EmptyStateView(
                      variant: variant,
                      onPrimary: () => primaryTaps++,
                      secondaryLabel: ' Go back ',
                      onSecondary: () => secondaryTaps++,
                    ),
                  ),
                );
                await tester.pumpAndSettle();

                // Default card and both actions must fit initially without scrolling.
                final cardRect = tester.getRect(find.byType(EmptyStateView));
                expect(cardRect.left, greaterThanOrEqualTo(0));
                expect(cardRect.right, lessThanOrEqualTo(size.width));
                expect(cardRect.top, greaterThanOrEqualTo(0));
                expect(cardRect.bottom, lessThanOrEqualTo(size.height));

                final primary = find.byKey(
                  const Key('empty_state_primary_action'),
                );
                final secondary = find.byKey(
                  const Key('empty_state_secondary_action'),
                );
                final primaryRect = tester.getRect(primary);
                final secondaryRect = tester.getRect(secondary);
                expect(primaryRect.height, greaterThanOrEqualTo(48));
                expect(primaryRect.bottom, lessThanOrEqualTo(size.height));
                expect(secondaryRect.height, greaterThanOrEqualTo(48));
                expect(secondaryRect.bottom, lessThanOrEqualTo(size.height));

                await tester.tap(primary);
                await tester.pump();
                expect(primaryTaps, 1);
                await tester.tap(secondary);
                await tester.pump();
                expect(secondaryTaps, 1);
                expect(tester.takeException(), isNull);
              },
            );
          }
        }
      }
    }
  });
}
