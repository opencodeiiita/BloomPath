import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/widgets/empty_state_view.dart';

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
          body: SizedBox(width: width, height: height, child: child),
        ),
      ),
    );
  }

  group('EmptyStateView copy', () {
    testWidgets('renders the empty variant copy by default', (tester) async {
      await tester.pumpWidget(
        wrap(theme: AppTheme.light, child: const EmptyStateView()),
      );

      expect(find.text('Nothing here yet'), findsOneWidget);
      expect(
        find.textContaining('Your first pathway will grow here'),
        findsOneWidget,
      );
    });

    testWidgets('renders offline copy', (tester) async {
      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: const EmptyStateView(variant: EmptyStateVariant.offline),
        ),
      );

      expect(find.text('You are offline'), findsOneWidget);
      expect(find.textContaining('sync again'), findsOneWidget);
    });

    testWidgets('renders quota-exceeded copy', (tester) async {
      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: const EmptyStateView(variant: EmptyStateVariant.quotaExceeded),
        ),
      );

      expect(find.text('Daily AI limit reached'), findsOneWidget);
      expect(find.textContaining('Curated templates'), findsOneWidget);
    });

    testWidgets('renders generic error copy', (tester) async {
      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: const EmptyStateView(variant: EmptyStateVariant.genericError),
        ),
      );

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.textContaining('on us, not you'), findsOneWidget);
    });

    testWidgets('custom title and message override the defaults', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: const EmptyStateView(
            title: 'No saved plans',
            message: 'Save a plan to find it here later.',
          ),
        ),
      );

      expect(find.text('No saved plans'), findsOneWidget);
      expect(find.text('Save a plan to find it here later.'), findsOneWidget);
      expect(find.text('Nothing here yet'), findsNothing);
    });
  });

  group('EmptyStateView actions', () {
    testWidgets('primary action fires its callback', (tester) async {
      var taps = 0;

      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: EmptyStateView(
            onPrimaryAction: () => taps++,
            primaryActionLabel: 'Browse Curated Templates',
          ),
        ),
      );

      await tester.tap(find.text('Browse Curated Templates'));
      await tester.pump();

      expect(taps, 1);
    });

    testWidgets('primary action is hidden when no callback is given', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(theme: AppTheme.light, child: const EmptyStateView()),
      );

      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('secondary action renders and fires only when provided', (
      tester,
    ) async {
      var secondaryTaps = 0;

      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: EmptyStateView(
            onPrimaryAction: () {},
            onSecondaryAction: () => secondaryTaps++,
            secondaryActionLabel: 'Maybe later',
          ),
        ),
      );

      expect(find.text('Maybe later'), findsOneWidget);
      await tester.tap(find.text('Maybe later'));
      await tester.pump();
      expect(secondaryTaps, 1);

      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          child: EmptyStateView(onPrimaryAction: () {}),
        ),
      );
      expect(find.byType(TextButton), findsNothing);
    });

    testWidgets('illustration is painted for every variant', (tester) async {
      for (final variant in EmptyStateVariant.values) {
        await tester.pumpWidget(
          wrap(
            theme: AppTheme.light,
            child: EmptyStateView(variant: variant),
          ),
        );

        expect(
          find.byType(CustomPaint),
          findsWidgets,
          reason: 'expected an illustration for $variant',
        );
      }
    });
  });

  group('EmptyStateView layout', () {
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
                child: EmptyStateView(
                  variant: EmptyStateVariant.quotaExceeded,
                  onPrimaryAction: () {},
                  onSecondaryAction: () {},
                ),
              ),
            );

            expect(tester.takeException(), isNull);
            expect(find.text('Daily AI limit reached'), findsOneWidget);
          },
        );
      }
    }

    testWidgets('stays scrollable rather than overflowing on short screens', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          theme: AppTheme.light,
          height: 320,
          textScale: 1.3,
          child: EmptyStateView(
            variant: EmptyStateVariant.genericError,
            onPrimaryAction: () {},
            onSecondaryAction: () {},
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  });
}
