import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/widgets/app_error_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pumpBanner(
  WidgetTester tester,
  AppErrorBanner banner, {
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
      home: Scaffold(body: banner),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void _expectSurface(
  WidgetTester tester,
  AppErrorBannerVariant variant,
  ThemeMode mode,
) {
  final background = switch ((variant, mode)) {
    (AppErrorBannerVariant.error, ThemeMode.dark) =>
      AppColors.errorContainerDark,
    (AppErrorBannerVariant.error, _) => AppColors.errorContainerLight,
    (_, ThemeMode.dark) => AppColors.warningContainerDark,
    _ => AppColors.warningContainerLight,
  };
  final card = find.descendant(
    of: find.byType(AppErrorBanner),
    matching: find.byWidgetPredicate(
      (widget) => widget is Material && widget.color == background,
    ),
  );
  expect(tester.getTopLeft(card), const Offset(AppSpacing.md, AppSpacing.md));
}

void main() {
  const message = 'Your saved plans are still available on this device.';
  const presets = [
    (AppErrorBanner.error(message: message), Icons.error_outline_rounded),
    (AppErrorBanner.offline(message: message), Icons.cloud_off_rounded),
    (
      AppErrorBanner.quotaExceeded(message: message),
      Icons.hourglass_top_rounded,
    ),
    (AppErrorBanner.warning(message: message), Icons.warning_amber_rounded),
  ];

  for (final (banner, icon) in presets) {
    final variant = banner.variant;
    group('AppErrorBanner.${variant.name}', () {
      testWidgets('announces a message without a title or actions', (
        tester,
      ) async {
        await _pumpBanner(tester, banner);
        expect(find.byIcon(icon), findsOneWidget);
        expect(find.byType(Text), findsOneWidget);
        expect(find.byType(TextButton), findsNothing);
        expect(find.byType(IconButton), findsNothing);
        expect(
          tester.getSemantics(find.text(message)),
          isSemantics(label: message, isLiveRegion: true),
        );
      });

      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        for (final (size, scale, retryLabel) in const [
          (Size(360, 640), 1.3, 'Retry'),
          (Size(390, 844), 1.3, 'Retry'),
          (Size(360, 640), 1.5, 'Browse Curated Templates'),
        ]) {
          testWidgets(
            'wraps retry below readable copy at $size ${mode.name}, ${scale}x',
            (tester) async {
              final actions = <String>[];
              await _pumpBanner(
                tester,
                AppErrorBanner(
                  variant: variant,
                  margin: AppSpacing.screenPadding,
                  title: 'Sync paused',
                  message: message,
                  retryLabel: retryLabel,
                  onRetry: () => actions.add('retry'),
                  onDismiss: () => actions.add('dismiss'),
                ),
                size: size,
                mode: mode,
                scale: scale,
              );

              _expectSurface(tester, variant, mode);
              expect(
                tester.getSemantics(find.text(message)),
                isSemantics(label: 'Sync paused\n$message', isLiveRegion: true),
              );
              await expectLater(tester, meetsGuideline(textContrastGuideline));
              await expectLater(
                tester,
                meetsGuideline(labeledTapTargetGuideline),
              );
              final retry = find.widgetWithText(TextButton, retryLabel);
              final dismiss = find.widgetWithIcon(
                IconButton,
                Icons.close_rounded,
              );
              expect(find.byTooltip('Dismiss'), findsOneWidget);
              final title = tester.getRect(find.text('Sync paused'));
              final body = tester.getRect(find.text(message));
              expect(body.width, greaterThan(size.width / 2));
              expect(
                tester.getTopLeft(retry).dy,
                greaterThanOrEqualTo(body.bottom),
              );
              expect(
                tester.getTopLeft(dismiss).dy,
                lessThanOrEqualTo(title.top),
              );
              expect(
                tester.getTopLeft(dismiss).dx,
                greaterThanOrEqualTo(title.right),
              );

              for (final button in [retry, dismiss]) {
                final bounds = tester.getRect(button);
                expect((Offset.zero & size).intersect(bounds), bounds);
                expect(bounds.width, greaterThanOrEqualTo(48));
                expect(bounds.height, greaterThanOrEqualTo(48));
                expect(button.hitTestable(), findsOneWidget);
                await tester.tap(button);
                await tester.pump();
              }
              expect(actions, ['retry', 'dismiss']);
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    });
  }

  testWidgets('allows independently labelled actions at 1.5x', (tester) async {
    const label = 'Browse Curated Templates';
    var retries = 0;
    var dismissals = 0;
    await _pumpBanner(
      tester,
      AppErrorBanner.quotaExceeded(
        message: message,
        retryLabel: label,
        onRetry: () => retries++,
      ),
      size: const Size(360, 640),
      scale: 1.5,
    );
    expect(find.byType(IconButton), findsNothing);
    expect(
      tester.getSemantics(find.text(label)),
      isSemantics(label: label, isButton: true, hasTapAction: true),
    );
    await tester.tap(find.text(label));
    await tester.pump();
    expect(retries, 1);

    await _pumpBanner(
      tester,
      AppErrorBanner.warning(
        message: message,
        dismissTooltip: 'Hide notice',
        onDismiss: () => dismissals++,
      ),
      scale: 1.5,
    );
    expect(find.byType(TextButton), findsNothing);
    await tester.tap(find.byTooltip('Hide notice'));
    await tester.pump();
    expect(dismissals, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps retry inline when space allows', (tester) async {
    await _pumpBanner(
      tester,
      AppErrorBanner(message: 'Sync paused', onRetry: () {}),
      size: const Size(844, 390),
    );
    final copy = tester.getRect(find.text('Sync paused'));
    final retry = tester.getRect(find.widgetWithText(TextButton, 'Retry'));
    expect(retry.left, greaterThan(copy.right));
    expect(retry.center.dy, copy.center.dy);
  });
}
