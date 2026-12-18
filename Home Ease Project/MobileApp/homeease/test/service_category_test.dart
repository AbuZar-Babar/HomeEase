import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/models/service_category.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/theme/home_ease_icons.dart';

void main() {
  group('ServiceCategory catalogue', () {
    test('CAT-01: every category has a key, both labels, an icon and a colour', () {
      final keys = <String>{};
      for (final c in ServiceCategory.all) {
        expect(c.key, isNotEmpty);
        expect(c.labelEn, isNotEmpty);
        expect(c.labelUr, isNotEmpty);
        expect(c.icon.fontFamily, 'MaterialSymbolsRounded');
        expect(c.color.a, 1.0);
        expect(keys.add(c.key), isTrue, reason: 'duplicate key ${c.key}');
      }
      expect(ServiceCategory.all.length, 9);
    });

    test('CAT-02: lookup by stored key and loose labels', () {
      expect(ServiceCategory.of('Cook'), ServiceCategory.cook);
      expect(ServiceCategory.of('cleaner'), ServiceCategory.cleaner);
      expect(ServiceCategory.of('Deep cleaning'), ServiceCategory.cleaner);
      expect(ServiceCategory.of('Childcare'), ServiceCategory.nanny);
      expect(ServiceCategory.of('Elder care'), ServiceCategory.caregiver);
      expect(ServiceCategory.of('Electrician'), ServiceCategory.electrician);
      expect(ServiceCategory.of(''), ServiceCategory.general);
      expect(ServiceCategory.of(null), ServiceCategory.general);
      expect(ServiceCategory.of('Gardener'), ServiceCategory.general);
    });

    test('CAT-03: LocalizationService helpers read the catalogue', () {
      for (final c in ServiceCategory.all) {
        expect(LocalizationService.getCategoryIcon(c.key), c.icon);
        expect(LocalizationService.getCategoryColor(c.key), c.color);
      }
      expect(LocalizationService.getCategoryIcon('Cook'), HomeEaseIcons.restaurant);
    });

    test('CAT-04: label follows the language', () {
      expect(ServiceCategory.cook.label(false), 'Cooking');
      expect(ServiceCategory.cook.label(true), 'کھانا پکانا');
    });
  });
}
