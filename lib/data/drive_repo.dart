import 'dart:typed_data';

import 'package:googleapis/drive/v3.dart' as drive;

import '../config.dart';
import 'auth.dart';

/// 드라이브 업로드 결과
class UploadedImage {
  const UploadedImage({required this.url, required this.shared});

  /// 시트에 넣을 주소 (드라이브 공유 링크. 앱은 이 링크를 썸네일 주소로 바꿔 보여 준다)
  final String url;

  /// "링크가 있는 모든 사용자" 공유에 성공했는지.
  /// 회사(Workspace) 계정은 관리자 정책으로 외부 공유가 막혀 있을 수 있다.
  final bool shared;
}

class DriveError implements Exception {
  const DriveError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 상품 사진을 사용자의 구글 드라이브에 올린다 (drive.file 권한: 이 앱이 만든 파일만 다룸).
class DriveRepository {
  DriveRepository(this._auth);
  final AuthService _auth;
  String? _folderId;

  Future<T> _call<T>(Future<T> Function(drive.DriveApi api) fn) async {
    for (var attempt = 0;; attempt++) {
      final auth = await _auth.driveClient();
      try {
        return await fn(drive.DriveApi(auth.client));
      } on drive.DetailedApiRequestError catch (e) {
        if (e.status == 401 && attempt == 0) {
          await _auth.invalidateToken(auth.accessToken);
          continue;
        }
        if (e.status == 403 && (e.message ?? '').contains('storageQuota')) {
          throw const DriveError('구글 드라이브 저장 공간이 부족해요.');
        }
        throw DriveError('드라이브 요청이 실패했어요 (${e.status}) ${e.message ?? ''}');
      } finally {
        auth.client.close();
      }
    }
  }

  Future<String?> _findFolder(drive.DriveApi api, String folderName) async {
    final name = folderName.replaceAll(r'\', r'\\').replaceAll("'", r"\'");
    final found = await api.files.list(
      q: "name = '$name' and mimeType = 'application/vnd.google-apps.folder' and trashed = false",
      spaces: 'drive',
      pageSize: 1,
      $fields: 'files(id)',
    );
    return found.files?.firstOrNull?.id;
  }

  /// 앱 전용 폴더를 찾고, 없으면 만든다. (drive.file 권한이라 앱이 만든 폴더만 검색된다)
  /// 예전 이름의 폴더가 있으면 새 이름으로 바꿔서 그대로 쓴다 (사진이 두 폴더로 나뉘지 않게).
  Future<String> _folder(drive.DriveApi api) async {
    final cached = _folderId;
    if (cached != null) return cached;
    final existing = await _findFolder(api, AppConfig.driveFolderName);
    if (existing != null) return _folderId = existing;
    for (final legacy in AppConfig.legacyDriveFolderNames) {
      final old = await _findFolder(api, legacy);
      if (old != null) {
        await api.files.update(drive.File(name: AppConfig.driveFolderName), old, $fields: 'id');
        return _folderId = old;
      }
    }
    final created = await api.files.create(
      drive.File(name: AppConfig.driveFolderName, mimeType: 'application/vnd.google-apps.folder'),
      $fields: 'id',
    );
    return _folderId = created.id!;
  }

  Future<UploadedImage> uploadImage(Uint8List bytes, {required String fileName, required String mimeType}) =>
      _call((api) async {
        final folder = await _folder(api);
        final file = await api.files.create(
          drive.File(name: fileName, parents: [folder]),
          uploadMedia: drive.Media(Stream.value(bytes), bytes.length, contentType: mimeType),
          $fields: 'id',
        );
        final id = file.id!;
        var shared = true;
        try {
          await api.permissions.create(drive.Permission(type: 'anyone', role: 'reader'), id, $fields: 'id');
        } on drive.DetailedApiRequestError {
          shared = false;
        }
        return UploadedImage(url: 'https://drive.google.com/file/d/$id/view', shared: shared);
      }).catchError((Object e) {
        // 폴더가 지워졌다면 다음에 다시 찾는다
        _folderId = null;
        throw e;
      });
}
