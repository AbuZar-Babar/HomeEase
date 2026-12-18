import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/screens/admin_dashboard_screen.dart';
import 'package:homeease/theme/home_ease_icons.dart';
import 'package:homeease/widgets/ui_kit.dart';

void main() {
  for (final size in const [Size(400, 900), Size(1280, 900)]) {
    testWidgets('ADM-BRAND: admin header shows the HomeEase brand mark at ${size.width.toInt()}px', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: AdminDashboardScreen(onLogout: () {})));
      await tester.pumpAndSettle();

      expect(find.byType(BrandMark), findsOneWidget);
      expect(find.byIcon(HomeEaseIcons.shield), findsNothing);
      expect(find.text('English').evaluate().isNotEmpty || find.text('اردو').evaluate().isNotEmpty, isTrue);
      expect(find.byIcon(HomeEaseIcons.logout), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
