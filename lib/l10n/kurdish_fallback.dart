import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

/// Flutter ships no Kurdish texts for its own widgets (copy, paste, dialog labels).
/// Sorani borrows the Arabic ones, which also gives it right-to-left layout, and
/// Kurmanji the Turkish ones. The app's own texts are properly translated.
const kurdishFallbackDelegates = <LocalizationsDelegate<dynamic>>[
  _Fallback<MaterialLocalizations>(GlobalMaterialLocalizations.delegate),
  _Fallback<CupertinoLocalizations>(GlobalCupertinoLocalizations.delegate),
  _Fallback<WidgetsLocalizations>(GlobalWidgetsLocalizations.delegate),
];

class _Fallback<T> extends LocalizationsDelegate<T> {
  const _Fallback(this._source);
  final LocalizationsDelegate<T> _source;

  static const _borrowed = {'ckb': Locale('ar'), 'ku': Locale('tr')};

  @override
  bool isSupported(Locale locale) => _borrowed.containsKey(locale.languageCode);

  @override
  Future<T> load(Locale locale) => _source.load(_borrowed[locale.languageCode]!);

  @override
  bool shouldReload(covariant LocalizationsDelegate<T> old) => false;
}
