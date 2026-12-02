import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small persisted settings: server address + theme.
class Prefs extends ChangeNotifier {
  Prefs._();
  static final Prefs I = Prefs._();

  static const _kServer = 'server_url';
  static const _kTheme = 'theme_mode';

  /// Build-time default:  flutter run --dart-define=API_URL=http://192.168.1.20:4000
  /// Android emulator reaches the PC's localhost as 10.0.2.2.
  static const _defaultServer = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:4000');

  late SharedPreferences _p;
  String _server = _defaultServer;
  ThemeMode _theme = ThemeMode.system;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    _server = _p.getString(_kServer) ?? (kIsWeb ? Uri.base.origin : _defaultServer);
    _theme = ThemeMode.values.firstWhere((m) => m.name == _p.getString(_kTheme), orElse: () => ThemeMode.system);
  }

  String get server => _server;

  /// Base for API calls: 'http://host:4000' (no trailing slash)
  String get apiBase => _server.replaceAll(RegExp(r'/+$'), '');

  Future<void> setServer(String url) async {
    var u = url.trim();
    if (u.isNotEmpty && !u.startsWith('http')) u = 'http://$u';
    _server = u.replaceAll(RegExp(r'/+$'), '');
    await _p.setString(_kServer, _server);
    notifyListeners();
  }

  ThemeMode get theme => _theme;
  Future<void> setTheme(ThemeMode m) async {
    _theme = m;
    await _p.setString(_kTheme, m.name);
    notifyListeners();
  }
}
