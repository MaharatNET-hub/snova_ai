import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/dictionary.dart';

/// Port of `src/lib/i18n.tsx` — three languages, RTL for Arabic and Urdu.
enum Lang { en, ar, ur }

extension LangX on Lang {
  String get code => name;
  TextDirection get direction => this == Lang.en ? TextDirection.ltr : TextDirection.rtl;
  bool get isRtl => this != Lang.en;
  Locale get locale => Locale(code);

  /// Label shown on the cycle button, matching the web app's rotation.
  String get nextLabel => switch (this) {
        Lang.en => 'العربية',
        Lang.ar => 'اردو',
        Lang.ur => 'English',
      };

  Lang get next => switch (this) {
        Lang.en => Lang.ar,
        Lang.ar => Lang.ur,
        Lang.ur => Lang.en,
      };
}

class I18n extends ChangeNotifier {
  static const _storageKey = 'lang';
  Lang _lang = Lang.ar;

  Lang get lang => _lang;
  TextDirection get dir => _lang.direction;
  bool get isAr => _lang == Lang.ar;
  bool get isRtl => _lang.isRtl;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_storageKey);
      final match = Lang.values.where((l) => l.code == stored);
      if (match.isNotEmpty) _lang = match.first;
    } catch (_) {
      // Storage is unavailable (private mode) — keep the default.
    }
    notifyListeners();
  }

  Future<void> setLang(Lang l) async {
    if (l == _lang) return;
    _lang = l;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, l.code);
    } catch (_) {
      // Ignore — the in-memory switch already took effect.
    }
  }

  void cycle() => setLang(_lang.next);

  /// Looks a key up in the active language, falling back to English and then
  /// to the key itself so a missing string is visible rather than blank.
  String t(String key) {
    return kDictionary[_lang.code]?[key] ?? kDictionary['en']?[key] ?? key;
  }

  /// Convenience for the many `lang === "ar" ? … : …` ternaries in the source.
  String pick({required String ar, required String en, String? ur}) {
    return switch (_lang) {
      Lang.ar => ar,
      Lang.ur => ur ?? ar,
      Lang.en => en,
    };
  }
}

/// Inherited access without threading the object through every constructor.
class I18nScope extends InheritedNotifier<I18n> {
  const I18nScope({super.key, required I18n i18n, required super.child}) : super(notifier: i18n);

  static I18n of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<I18nScope>();
    assert(scope != null, 'I18nScope is missing from the widget tree');
    return scope!.notifier!;
  }
}

extension I18nContext on BuildContext {
  I18n get i18n => I18nScope.of(this);
  String tr(String key) => I18nScope.of(this).t(key);
}
