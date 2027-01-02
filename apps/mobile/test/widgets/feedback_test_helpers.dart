import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const feedbackSizes = <Size>[Size(360, 844), Size(390, 844)];
const feedbackScales = <double>[1.0, 1.3];

void configureFeedbackView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Widget buildFeedbackHost({
  required Widget child,
  required ThemeData theme,
  double textScale = 1.0,
  bool scrollable = false,
  TextDirection textDirection = TextDirection.ltr,
}) {
  final content = Padding(padding: AppSpacing.screenPadding, child: child);
  return MaterialApp(
    theme: theme,
    builder: (context, appChild) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: Directionality(textDirection: textDirection, child: appChild!),
    ),
    home: Scaffold(
      body: scrollable
          ? ListView(
              children: [
                content,
                const Padding(
                  padding: AppSpacing.screenPadding,
                  child: Text('Surrounding content'),
                ),
              ],
            )
          : Center(child: content),
    ),
  );
}

bool isFocusInside(WidgetTester tester, Key key) {
  final focusedContext = FocusManager.instance.primaryFocus?.context;
  if (focusedContext == null) return false;
  final targetElement = tester.element(find.byKey(key));
  if (focusedContext == targetElement) return true;
  var found = false;
  focusedContext.visitAncestorElements((element) {
    if (element == targetElement) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}
