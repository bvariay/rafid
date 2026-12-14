import 'package:flutter/foundation.dart';
import 'db.dart';

/// Branding and basic settings, editable from the Settings screen.
class AppState {
  static final storeName = ValueNotifier<String>('اسم المتجر');
  static final logoPath = ValueNotifier<String>('');
  static final currency = ValueNotifier<String>('ر.ي');

  static Future<void> load() async {
    storeName.value = await Db.getSetting('store_name', 'اسم المتجر');
    logoPath.value = await Db.getSetting('logo_path', '');
    currency.value = await Db.getSetting('currency', 'ر.ي');
  }

  static Future<void> save({String? name, String? logo, String? cur}) async {
    if (name != null) {
      storeName.value = name;
      await Db.setSetting('store_name', name);
    }
    if (logo != null) {
      logoPath.value = logo;
      await Db.setSetting('logo_path', logo);
    }
    if (cur != null) {
      currency.value = cur;
      await Db.setSetting('currency', cur);
    }
  }
}
