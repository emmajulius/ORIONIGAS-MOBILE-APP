import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocaleProvider with ChangeNotifier {
  Locale _locale = const Locale('sw');

  Locale get locale => _locale;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('locale') ?? 'sw';
    _locale = Locale(code == 'en' ? 'en' : 'sw');
    notifyListeners();
  }

  Future<void> setLocale(String code) async {
    _locale = Locale(code == 'en' ? 'en' : 'sw');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale', _locale.languageCode);
    notifyListeners();
  }
}
