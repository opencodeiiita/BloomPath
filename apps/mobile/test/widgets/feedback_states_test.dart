import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/widgets/app_error_banner.dart';
import 'package:bloompath/widgets/empty_state_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final dark in [false, true]) {
    for (final width in [360.0, 390.0]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('feedback layouts width=$width dark=$dark scale=$scale', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 844);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          Future<void> show(Widget child) => tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.dark : AppTheme.light,
              home: Scaffold(
                body: MediaQuery(
                  data: MediaQueryData(
                    size: Size(width, 844),
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          );

          for (final state in EmptyState.values) {
            var primary = 0;
            var secondary = 0;
            await show(
              EmptyStateView(
                state: state,
                onPrimary: () => primary++,
                secondaryLabel: 'Go back',
                onSecondary: () => secondary++,
              ),
            );
            expect(find.text(state.title), findsOneWidget);
            expect(find.text(state.subtitle), findsOneWidget);
            await tester.tap(find.text(state.action));
            await tester.tap(find.text('Go back'));
            expect([primary, secondary], [1, 1]);
            expect(tester.takeException(), isNull);
          }
          for (final kind in BannerKind.values) {
            var retries = 0;
            var dismissals = 0;
            await show(
              AppErrorBanner(
                kind: kind,
                message: 'We couldn’t refresh your saved plans.',
                onRetry: () => retries++,
                onDismiss: () => dismissals++,
              ),
            );
            expect(
              find.text('We couldn’t refresh your saved plans.'),
              findsOneWidget,
            );
            await tester.tap(find.text('Retry'));
            await tester.tap(find.byTooltip('Close'));
            expect([retries, dismissals], [1, 1]);
            expect(tester.takeException(), isNull);
          }
        });
      }
    }
  }

  testWidgets('custom copy and optional actions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              EmptyStateView(
                state: EmptyState.empty,
                title: 'Saved plans',
                subtitle: 'Nothing saved yet',
                primaryLabel: 'Explore',
                onPrimary: () {},
              ),
              const AppErrorBanner(
                message: 'Offline',
                kind: BannerKind.offline,
              ),
            ],
          ),
        ),
      ),
    );
    for (final text in [
      'Saved plans',
      'Nothing saved yet',
      'Explore',
      'Offline',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(IconButton), findsNothing);
  });
}
