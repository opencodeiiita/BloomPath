import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/widgets/app_error_banner.dart';
import 'package:bloompath/widgets/empty_state_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    double width = 360,
    double height = 844,
    double scale = 1,
    bool dark = false,
    bool rtl = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, height);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark : AppTheme.light,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(
              size: Size(width, height),
              textScaler: TextScaler.linear(scale),
            ),
            child: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  for (final kind in StateKind.values) {
    for (final dark in [false, true]) {
      for (final width in [360.0, 390.0]) {
        for (final scale in [1.0, 1.3]) {
          final config = '${kind.name} dark=$dark width=$width scale=$scale';
          testWidgets('card actions $config', (tester) async {
            final taps = <String>[];
            await show(
              tester,
              EmptyStateView(
                kind: kind,
                onPrimary: () => taps.add('primary'),
                secondary: (
                  label: 'Later',
                  onPressed: () => taps.add('secondary'),
                ),
              ),
              width: width,
              scale: scale,
              dark: dark,
            );
            expect(find.text(kind.title), findsOneWidget);
            expect(find.text(kind.subtitle), findsOneWidget);
            await tester.tap(find.text(kind.action));
            await tester.tap(find.text('Later'));
            expect(taps, ['primary', 'secondary']);
          });
          testWidgets('inline actions $config', (tester) async {
            final taps = <String>[];
            await show(
              tester,
              AppErrorBanner(
                kind: kind,
                message: kind.subtitle,
                onRetry: () => taps.add('retry'),
                onDismiss: () => taps.add('dismiss'),
              ),
              width: width,
              scale: scale,
              dark: dark,
            );
            expect(find.text(kind.subtitle), findsOneWidget);
            await tester.tap(find.text('Retry'));
            await tester.tap(find.byTooltip('Close'));
            expect(taps, ['retry', 'dismiss']);
          });
        }
      }
    }
  }
  testWidgets('no callbacks means no phantom actions', (tester) async {
    await show(tester, const ListViewExample());
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(IconButton), findsNothing);
    expect(find.text(StateKind.offline.title), findsOneWidget);
  });

  testWidgets('custom copy remains reachable in short RTL viewports', (
    tester,
  ) async {
    var pressed = false;
    await show(
      tester,
      EmptyStateView(
        kind: StateKind.empty,
        title: 'Your garden',
        subtitle:
            'A longer translated explanation that can wrap over many lines.',
        primaryLabel: 'Start a new routine',
        onPrimary: () => pressed = true,
      ),
      width: 320,
      height: 280,
      scale: 2,
      rtl: true,
    );
    expect(find.text('Your garden'), findsOneWidget);
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    expect(pressed, isTrue);
  });

  testWidgets('banner announces updates and provides labelled tap targets', (
    tester,
  ) async {
    await show(
      tester,
      AppErrorBanner(
        message: 'Sync paused',
        retryLabel: 'Sync again',
        onRetry: () {},
        onDismiss: () {},
      ),
      scale: 1.3,
    );
    expect(
      tester
          .widgetList<Semantics>(find.byType(Semantics))
          .any((s) => s.properties.liveRegion == true),
      isTrue,
    );
    expect(find.text('Sync again'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });
}

class ListViewExample extends StatelessWidget {
  const ListViewExample({super.key});
  @override
  Widget build(BuildContext context) => ListView(
    children: const [
      EmptyStateView(kind: StateKind.empty),
      AppErrorBanner(kind: StateKind.offline),
    ],
  );
}
