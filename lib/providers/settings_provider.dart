import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../models/app_settings.dart';

class SettingsProvider extends ChangeNotifier {
  AppSettings _settings = const AppSettings();
  bool _loaded = false;

  AppSettings get settings => _settings;
  bool get loaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AppConstants.prefSettingsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _settings = AppSettings.fromJson(map);
      } catch (_) {
        _settings = const AppSettings();
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> update(AppSettings Function(AppSettings current) transform) async {
    _settings = transform(_settings);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AppConstants.prefSettingsKey,
      jsonEncode(_settings.toJson()),
    );
  }

  Future<void> resetToDefaults() async {
    _settings = const AppSettings();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AppConstants.prefSettingsKey,
      jsonEncode(_settings.toJson()),
    );
  }

  Future<void> toggleExcludedFolder(String folderPath) async {
    final normalized = folderPath.trim();
    if (normalized.isEmpty) return;
    final list = List<String>.from(_settings.excludedFolders);
    if (list.contains(normalized)) {
      list.remove(normalized);
    } else {
      list.add(normalized);
    }
    await update((s) => s.copyWith(excludedFolders: list));
  }
}
