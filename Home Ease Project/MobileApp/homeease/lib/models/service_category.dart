import 'package:flutter/material.dart';

import '../theme/home_ease_icons.dart';

/// One household service HomeEase offers.
///
/// This is the single source for a category's label, icon and colour. Home
/// tiles, map filters, Post a Job, the job feed, booking cards and the admin
/// charts all read from [ServiceCategory.all], so a category looks the same
/// everywhere.
class ServiceCategory {
  const ServiceCategory({
    required this.key,
    required this.labelEn,
    required this.labelUr,
    required this.icon,
    required this.color,
  });

  /// The value stored in the database (`worker_profiles.category`,
  /// `job_posts.category`), e.g. `Cook`.
  final String key;
  final String labelEn;
  final String labelUr;
  final IconData icon;

  /// Accent used for the icon and its tinted chip. Mid-tone, readable on the
  /// dark surfaces.
  final Color color;

  String label(bool isUrdu) => isUrdu ? labelUr : labelEn;

  /// The tinted fill behind the icon on tiles and chips.
  Color get tint => color.withValues(alpha: 0.16);

  static const cook = ServiceCategory(
    key: 'Cook',
    labelEn: 'Cooking',
    labelUr: 'کھانا پکانا',
    icon: HomeEaseIcons.restaurant,
    color: Color(0xFFE8916F),
  );
  static const cleaner = ServiceCategory(
    key: 'Cleaner',
    labelEn: 'Cleaning',
    labelUr: 'صفائی',
    icon: HomeEaseIcons.cleaningServices,
    color: Color(0xFF6FB6D9),
  );
  static const maid = ServiceCategory(
    key: 'Maid',
    labelEn: 'Maid',
    labelUr: 'گھریلو مدد',
    icon: HomeEaseIcons.dryCleaning,
    color: Color(0xFF7FC4AE),
  );
  static const nanny = ServiceCategory(
    key: 'Nanny',
    labelEn: 'Childcare',
    labelUr: 'آیا / دیکھ بھال',
    icon: HomeEaseIcons.childCare,
    color: Color(0xFFE7B75F),
  );
  static const caregiver = ServiceCategory(
    key: 'Caregiver',
    labelEn: 'Caregiver',
    labelUr: 'بزرگوں کی دیکھ بھال',
    icon: HomeEaseIcons.elderly,
    color: Color(0xFFC792D0),
  );
  static const electrician = ServiceCategory(
    key: 'Electrician',
    labelEn: 'Electrician',
    labelUr: 'الیکٹریشن',
    icon: HomeEaseIcons.electricalServices,
    color: Color(0xFFF2C14E),
  );
  static const plumber = ServiceCategory(
    key: 'Plumber',
    labelEn: 'Plumber',
    labelUr: 'پلمبر',
    icon: HomeEaseIcons.plumbing,
    color: Color(0xFF6E9FE6),
  );
  static const painter = ServiceCategory(
    key: 'Painter',
    labelEn: 'Painter',
    labelUr: 'پینٹر',
    icon: HomeEaseIcons.formatPaint,
    color: Color(0xFFE68AA6),
  );
  static const carpenter = ServiceCategory(
    key: 'Carpenter',
    labelEn: 'Carpenter',
    labelUr: 'بڑھئی',
    icon: HomeEaseIcons.carpenter,
    color: Color(0xFFC9A27E),
  );

  /// Used for anything that matches no known category.
  static const general = ServiceCategory(
    key: 'General',
    labelEn: 'Home help',
    labelUr: 'گھریلو کام',
    icon: HomeEaseIcons.homeRepairService,
    color: Color(0xFFA1A1AA),
  );

  /// Every category, in the order the app shows them.
  static const List<ServiceCategory> all = [
    cleaner,
    cook,
    nanny,
    electrician,
    plumber,
    maid,
    caregiver,
    painter,
    carpenter,
  ];

  /// Finds the category for a stored value or a loose label such as
  /// "Deep cleaning" or "Elder care". Falls back to [general].
  static ServiceCategory of(String? value) {
    final raw = (value ?? '').trim().toLowerCase();
    if (raw.isEmpty) return general;
    for (final c in all) {
      if (c.key.toLowerCase() == raw) return c;
    }
    if (raw.contains('clean')) return cleaner;
    if (raw.contains('cook') || raw.contains('chef') || raw.contains('kitchen')) return cook;
    if (raw.contains('nanny') || raw.contains('child') || raw.contains('baby')) return nanny;
    if (raw.contains('care') || raw.contains('elder') || raw.contains('nurse')) return caregiver;
    if (raw.contains('maid') || raw.contains('domestic') || raw.contains('house')) return maid;
    if (raw.contains('electric')) return electrician;
    if (raw.contains('plumb')) return plumber;
    if (raw.contains('paint')) return painter;
    if (raw.contains('carpent') || raw.contains('wood')) return carpenter;
    return general;
  }
}
