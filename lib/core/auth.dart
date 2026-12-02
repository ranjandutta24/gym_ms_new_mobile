import 'package:flutter/foundation.dart';

import 'api.dart';

enum AuthStatus { loading, guest, authed }

const _reasons = {
  'SESSION_TIMEOUT': 'You were signed out after a period of inactivity.',
  'SESSION_EXPIRED': 'Your session ended. Sign in again to continue.',
  'SESSION_REVOKED': 'You were signed out. Sign in again to continue.',
  'ACCOUNT_INACTIVE': 'Your account is not active. Contact the front desk.',
};

/// Who is signed in. Restores the session on app start using the stored refresh token.
class AuthController extends ChangeNotifier {
  AuthStatus status = AuthStatus.loading;
  Map<String, dynamic>? user;
  Map<String, dynamic>? session;
  String? signOutReason;

  bool get isAdmin => user?['role'] == 'admin';
  String get displayName => '${user?['fullName'] ?? user?['email'] ?? user?['phone'] ?? 'Admin'}';

  AuthController() {
    Api.I.onAuthLost = (code, _) => _clear(code);
    Api.I.onRefreshed = (p) {
      if (status == AuthStatus.authed) {
        user = (p['user'] as Map).cast<String, dynamic>();
        session = (p['session'] as Map?)?.cast<String, dynamic>();
        notifyListeners();
      }
    };
  }

  Future<void> restore() async {
    if (!await Api.I.hasRefreshToken()) {
      status = AuthStatus.guest;
      notifyListeners();
      return;
    }
    try {
      _apply(await Api.I.refresh());
    } catch (_) {
      status = AuthStatus.guest;
      notifyListeners();
    }
  }

  void _apply(Map<String, dynamic> p) {
    user = (p['user'] as Map).cast<String, dynamic>();
    session = (p['session'] as Map?)?.cast<String, dynamic>();
    status = AuthStatus.authed;
    signOutReason = null;
    notifyListeners();
  }

  Future<void> login(String loginId, String password) async {
    final r = await Api.I.post('/auth/login', {'login': loginId.trim(), 'password': password, 'deviceType': Api.I.deviceType}, true);
    await Api.I.setTokens(r.map);
    _apply(r.map);
  }

  Future<void> logout({bool everywhere = false}) async {
    try {
      await Api.I.post(everywhere ? '/auth/logout-all' : '/auth/logout', {}, true);
    } catch (_) {/* session may already be gone */}
    await _clear(null);
  }

  Future<void> _clear(String? code) async {
    final wasAuthed = status == AuthStatus.authed;
    await Api.I.clearTokens();
    user = null;
    session = null;
    status = AuthStatus.guest;
    if (wasAuthed && code != null) signOutReason = _reasons[code] ?? _reasons['SESSION_REVOKED'];
    notifyListeners();
  }

  void clearReason() {
    signOutReason = null;
    notifyListeners();
  }
}
