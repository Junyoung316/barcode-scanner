import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis_auth/googleapis_auth.dart' as gapis;

import '../config.dart';

/// 로그인 후 시트 권한을 다시 받아야 할 때 (사용자가 권한을 끊었거나 처음 로그인)
class NeedsAuthorization implements Exception {
  const NeedsAuthorization();
  @override
  String toString() => '구글 시트 권한이 필요해요. 다시 로그인해 주세요.';
}

/// google_sign_in 7.x 를 감싼 서비스.
/// 토큰은 구글 SDK 가 관리하고, 앱은 필요할 때마다 액세스 토큰을 받아 쓴다.
class AuthService {
  AuthService();

  final _signIn = GoogleSignIn.instance;
  final _userController = StreamController<GoogleSignInAccount?>.broadcast();
  GoogleSignInAccount? _user;
  bool _initialized = false;

  GoogleSignInAccount? get currentUser => _user;
  Stream<GoogleSignInAccount?> get userChanges => _userController.stream;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await _signIn.initialize(
      clientId: Platform.isIOS && AppConfig.iosClientId.isNotEmpty ? AppConfig.iosClientId : null,
      serverClientId: AppConfig.webClientId.isNotEmpty ? AppConfig.webClientId : null,
    );
    _signIn.authenticationEvents.listen((event) {
      switch (event) {
        case GoogleSignInAuthenticationEventSignIn(:final user):
          _setUser(user);
        case GoogleSignInAuthenticationEventSignOut():
          _setUser(null);
      }
    }, onError: (Object _) => _setUser(null));

    // 이전에 로그인한 적이 있으면 조용히 복원 (응답이 없으면 5초 뒤 포기하고 로그인 화면으로)
    try {
      final restored = await _signIn.attemptLightweightAuthentication()?.timeout(const Duration(seconds: 5));
      if (restored != null) _setUser(restored);
    } catch (e) {
      debugPrint('[auth] lightweight auth skipped: $e');
    }
  }

  void _setUser(GoogleSignInAccount? user) {
    _user = user;
    _userController.add(user);
  }

  /// 로그인 버튼에서 호출. 로그인과 시트 권한 요청을 한 번에 처리한다.
  /// (권한 요청은 사용자 동작 안에서 해야 하는 플랫폼이 있어서 여기서 같이 한다)
  Future<void> signIn() async {
    final user = await _signIn.authenticate(scopeHint: AppConfig.scopes);
    await user.authorizationClient.authorizeScopes(AppConfig.scopes);
    _setUser(user);
  }

  /// 권한이 사라졌을 때 다시 요청 (버튼에서 호출)
  Future<void> reauthorize() async {
    final user = _user;
    if (user == null) return signIn();
    await user.authorizationClient.authorizeScopes(AppConfig.scopes);
  }

  Future<void> signOut() async {
    await _signIn.signOut();
    _setUser(null);
  }

  /// 조용히 액세스 토큰을 받는다. 권한이 없으면 NeedsAuthorization.
  /// interactive=true 면 권한이 없을 때 사용자에게 동의 화면을 띄운다 (버튼을 누른 뒤에만 쓸 것).
  Future<GoogleSignInClientAuthorization> _authorization(List<String> scopes, {bool interactive = false}) async {
    final user = _user;
    if (user == null) throw const NeedsAuthorization();
    final authz = await user.authorizationClient.authorizationForScopes(scopes) ??
        (interactive ? await user.authorizationClient.authorizeScopes(scopes) : null);
    if (authz == null) throw const NeedsAuthorization();
    return authz;
  }

  /// googleapis 용 인증 클라이언트 (시트 권한). 사용 후 close() 해야 한다.
  Future<({gapis.AuthClient client, String accessToken})> authClient() async {
    final authz = await _authorization(AppConfig.scopes);
    return (client: authz.authClient(scopes: AppConfig.scopes), accessToken: authz.accessToken);
  }

  /// 드라이브 권한 클라이언트. 처음 쓸 때 사용자에게 드라이브 권한 동의를 받는다.
  Future<({gapis.AuthClient client, String accessToken})> driveClient() async {
    final authz = await _authorization(AppConfig.driveScopes, interactive: true);
    return (client: authz.authClient(scopes: AppConfig.driveScopes), accessToken: authz.accessToken);
  }

  /// 사진을 고르기 전에 드라이브 권한부터 받아 둔다 (사진을 고른 뒤 거절되는 일이 없게)
  Future<void> ensureDriveAccess() => _authorization(AppConfig.driveScopes, interactive: true);

  /// 401 을 받았을 때: 캐시된 토큰을 지우면 다음 요청에서 새 토큰을 받는다.
  Future<void> invalidateToken(String accessToken) async {
    final user = _user;
    if (user == null) return;
    await user.authorizationClient.clearAuthorizationToken(accessToken: accessToken);
  }

  void dispose() => _userController.close();
}
