import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/widgets/empty_state_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _presets = [
  (
    view: EmptyStateView.empty(),
    title: 'Your garden is ready',
    hint: 'curated template',
    primary: 'Browse Curated Templates',
    secondary: 'Create a Plan',
  ),
  (
    view: EmptyStateView.offline(),
    title: "You're offline right now",
    hint: 'saved plans',
    primary: 'Retry',
    secondary: 'View Saved Plans',
  ),
  (
    view: EmptyStateView.quotaExceeded(),
    title: 'Daily AI limit reached',
    hint: 'try again tomorrow',
    primary: 'Browse Curated Templates',
    secondary: 'Try Again',
  ),
  (
    view: EmptyStateView.error(),
    title: "Something didn't load",
    hint: 'progress is safe',
    primary: 'Retry',
    secondary: 'Go Back',
  ),
];

Future<void> _pumpView(
  WidgetTester tester,
  Widget view, {
  Size size = const Size(390, 844),
  ThemeMode mode = ThemeMode.light,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: view),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  final artwork = find.descendant(
    of: find.byType(ExcludeSemantics),
    matching: find.byType(CustomPaint),
  );

  testWidgets('repaints the artwork when the state or palette changes', (
    tester,
  ) async {
    CustomPainter painter() => tester.widget<CustomPaint>(artwork).painter!;

    await _pumpView(tester, const EmptyStateView());
    final original = painter();
    await _pumpView(tester, const EmptyStateView.empty(title: 'New title'));
    expect(painter().shouldRepaint(original), isFalse);

    await _pumpView(tester, const EmptyStateView.offline());
    final offline = painter();
    expect(offline.shouldRepaint(original), isTrue);
    await _pumpView(
      tester,
      const EmptyStateView.offline(),
      mode: ThemeMode.dark,
    );
    expect(painter().shouldRepaint(offline), isTrue);
  });

  for (final preset in _presets) {
    final variant = preset.view.variant;

    group('EmptyStateView.${variant.name}', () {
      testWidgets('shows guidance and no buttons without callbacks', (
        tester,
      ) async {
        await _pumpView(tester, preset.view);
        expect(
          tester.getSemantics(find.text(preset.title)),
          isSemantics(label: preset.title, isHeader: true),
        );
        expect(find.textContaining(preset.hint), findsOneWidget);
        expect(artwork, findsOneWidget);
        expect(find.bySubtype<ButtonStyleButton>(), findsNothing);
      });

      testWidgets('supports custom copy, artwork and accessible actions', (
        tester,
      ) async {
        const replacement = Icon(
          Icons.spa_outlined,
          semanticLabel: 'Decorative leaf',
        );
        final actions = <String>[];
        await _pumpView(
          tester,
          EmptyStateView(
            variant: variant,
            title: 'Evening walks',
            subtitle: 'Choose a route to get started.',
            illustration: replacement,
            primaryActionLabel: 'Choose route',
            secondaryActionLabel: 'Later',
            onPrimaryAction: () => actions.add('choose'),
            onSecondaryAction: () => actions.add('later'),
          ),
        );
        expect(find.text('Evening walks'), findsOneWidget);
        expect(find.text('Choose a route to get started.'), findsOneWidget);
        expect(find.text(preset.title), findsNothing);
        expect(find.textContaining(preset.hint), findsNothing);
        expect(find.byWidget(replacement), findsOneWidget);
        expect(artwork, findsNothing);
        expect(find.bySemanticsLabel(RegExp('Decorative leaf')), findsNothing);
        for (final label in ['Choose route', 'Later']) {
          final button = find.text(label);
          expect(
            tester.getSemantics(button),
            isSemantics(label: label, isButton: true, hasTapAction: true),
          );
          await tester.tap(button);
          await tester.pump();
        }
        expect(actions, ['choose', 'later']);
      });

      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        for (final (size, scale) in const [
          (Size(360, 640), 1.3),
          (Size(390, 844), 1.3),
          (Size(360, 640), 1.5),
          (Size(640, 320), 1.5),
        ]) {
          testWidgets(
            'both actions are reachable at $size ${mode.name}, ${scale}x',
            (tester) async {
              final actions = <String>[];
              await _pumpView(
                tester,
                EmptyStateView(
                  variant: variant,
                  onPrimaryAction: () => actions.add('primary'),
                  onSecondaryAction: () => actions.add('secondary'),
                ),
                size: size,
                mode: mode,
                scale: scale,
              );

              if (scale == 1.3) {
                await expectLater(
                  tester,
                  meetsGuideline(textContrastGuideline),
                );
                await expectLater(
                  tester,
                  meetsGuideline(labeledTapTargetGuideline),
                );
              }
              for (final button in [
                find.widgetWithText(FilledButton, preset.primary),
                find.widgetWithText(OutlinedButton, preset.secondary),
              ]) {
                // Both actions must already fit on the phone at 1.3x.
                if (scale > 1.3) {
                  await tester.ensureVisible(button);
                  await tester.pumpAndSettle();
                }
                final bounds = tester.getRect(button);
                expect((Offset.zero & size).intersect(bounds), bounds);
                expect(bounds.width, greaterThanOrEqualTo(48));
                expect(bounds.height, greaterThanOrEqualTo(48));
                expect(button.hitTestable(), findsOneWidget);
                await tester.tap(button);
                await tester.pump();
              }
              expect(actions, ['primary', 'secondary']);
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    });
  }

  testWidgets('each action can be supplied independently', (tester) async {
    await _pumpView(tester, EmptyStateView.offline(onPrimaryAction: () {}));
    expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);

    await _pumpView(
      tester,
      EmptyStateView.quotaExceeded(onSecondaryAction: () {}),
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Try Again'), findsOneWidget);
  });

  testWidgets(
    'fits inside a scrolling list and stays centered on wide screens',
    (tester) async {
      await _pumpView(
        tester,
        ListView(children: const [EmptyStateView.offline()]),
        size: const Size(900, 600),
      );
      expect(find.byType(Scrollable), findsOneWidget);
      final card = tester.getRect(find.byType(Card));
      expect(card.width, 420);
      expect(card.center.dx, 450);
    },
  );
}
