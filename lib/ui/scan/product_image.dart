import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../config.dart';
import '../../data/auth.dart';
import '../../data/db.dart';
import '../../providers.dart';
import '../theme.dart';
import '../widgets.dart';
import 'viewfinder.dart';

enum ImageAction { camera, gallery, url, remove }

/// 사진 찍기 / 앨범 / URL 입력 / 지우기 중 고르는 시트
Future<ImageAction?> showImageActionSheet(BuildContext context, {bool allowUrl = true, bool allowRemove = false}) =>
    showModalBottomSheet<ImageAction>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('사진 찍기'),
            onTap: () => Navigator.pop(context, ImageAction.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('앨범에서 고르기'),
            onTap: () => Navigator.pop(context, ImageAction.gallery),
          ),
          if (allowUrl)
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('이미지 URL 입력'),
              onTap: () => Navigator.pop(context, ImageAction.url),
            ),
          if (allowRemove)
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.red),
              title: const Text('이미지 지우기', style: TextStyle(color: AppColors.red)),
              onTap: () => Navigator.pop(context, ImageAction.remove),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );

/// 사진을 찍거나 앨범에서 골라 드라이브에 올리고 시트에 넣을 주소를 돌려준다. 취소하면 null.
Future<String?> pickAndUploadImage(
  BuildContext context,
  WidgetRef ref, {
  required String barcode,
  required ImageSource source,
}) async {
  final auth = ref.read(authServiceProvider);
  final driveRepo = ref.read(driveRepoProvider);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);

  try {
    // 사진을 고른 뒤에 권한이 거절되지 않도록 드라이브 권한을 먼저 받는다
    await auth.ensureDriveAccess();
  } catch (e) {
    messenger.showSnackBar(const SnackBar(content: Text('구글 드라이브 권한이 있어야 사진을 올릴 수 있어요.')));
    return null;
  }

  Future<XFile?> pick() => ImagePicker().pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
        requestFullMetadata: false,
      );
  final XFile? file;
  try {
    // 사진 찍기는 바코드 스캔 카메라를 잠시 끈 다음에 연다 (카메라는 한 곳에서만 쓸 수 있다)
    file = source == ImageSource.camera ? await withScannerPaused(pick) : await pick();
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('사진을 불러오지 못했어요. ${friendlyError(e)}')));
    return null;
  }
  if (file == null || !context.mounted) return null;

  showAppProgress(context, title: '사진 올리는 중…', message: '구글 드라이브에 사진을 올리고 있어요.\n잠시만 기다려 주세요.');
  try {
    final bytes = await file.readAsBytes();
    final ext = _extension(file.name);
    final stamp = DateTime.now().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
    final uploaded = await driveRepo.uploadImage(
      bytes,
      fileName: '${barcode}_$stamp.$ext',
      mimeType: _mimeTypes[ext] ?? 'image/jpeg',
    );
    navigator.pop();
    if (!uploaded.shared) {
      messenger.showSnackBar(const SnackBar(
        duration: Duration(seconds: 6),
        content: Text('사진은 올렸지만 링크 공유가 막혀 있어요(회사 계정 정책). '
            '드라이브의 "${AppConfig.driveFolderName}" 폴더를 "링크가 있는 모든 사용자"로 공유해야 이미지가 보여요.'),
      ));
    }
    return uploaded.url;
  } on NeedsAuthorization {
    navigator.pop();
    messenger.showSnackBar(const SnackBar(content: Text('구글 드라이브 권한이 있어야 사진을 올릴 수 있어요.')));
    return null;
  } catch (e) {
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text('사진을 올리지 못했어요. ${friendlyError(e)}')));
    return null;
  }
}

const _mimeTypes = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'heic': 'image/heic',
  'heif': 'image/heif',
  'webp': 'image/webp',
  'gif': 'image/gif',
};

String _extension(String name) {
  final i = name.lastIndexOf('.');
  final ext = i < 0 ? '' : name.substring(i + 1).toLowerCase();
  return _mimeTypes.containsKey(ext) ? ext : 'jpg';
}

/// 이미지 URL 직접 입력 (http/https 만)
Future<String?> askImageUrl(BuildContext context, {String initial = ''}) => showAppInputDialog(
      context,
      icon: Icons.link,
      title: '이미지 URL',
      message: '이미지 주소나 구글 드라이브 공유 링크를 붙여 넣어 주세요.',
      hint: 'https://…',
      initial: initial,
      keyboardType: TextInputType.url,
      validator: (v) {
        final u = Uri.tryParse(v);
        return (u != null && (u.scheme == 'https' || u.scheme == 'http') && u.host.isNotEmpty)
            ? null
            : 'http(s) 주소를 넣어 주세요';
      },
    );

/// 이미 시트에 있는 상품의 이미지를 넣거나 바꾼다. 바뀐 상품을 돌려준다 (취소하면 null).
Future<Product?> editProductImage(BuildContext context, WidgetRef ref, Product p) async {
  final hasImageColumn = (ref.read(settingsProvider).value?.column('image') ?? '').isNotEmpty;
  final messenger = ScaffoldMessenger.of(context);
  if (!hasImageColumn) {
    messenger.showSnackBar(const SnackBar(content: Text('시트에 이미지 열이 연결되어 있지 않아요. 설정 › 바꾸기에서 연결해 주세요.')));
    return null;
  }
  final hasImage = (p.imageUrl ?? '').isNotEmpty;
  final action = await showImageActionSheet(context, allowRemove: hasImage);
  if (action == null || !context.mounted) return null;

  final Future<String?> pending = switch (action) {
    ImageAction.camera => pickAndUploadImage(context, ref, barcode: p.barcode, source: ImageSource.camera),
    ImageAction.gallery => pickAndUploadImage(context, ref, barcode: p.barcode, source: ImageSource.gallery),
    ImageAction.url => askImageUrl(context, initial: p.imageUrl ?? ''),
    ImageAction.remove => Future.value(''),
  };
  final url = await pending;
  if (url == null) return null;

  final sync = ref.read(syncServiceProvider);
  Future<Product> save() => sync.setProductImage(p, url);
  try {
    Product updated;
    try {
      updated = await save();
    } on NeedsAuthorization {
      await ref.read(authServiceProvider).reauthorize();
      updated = await save();
    }
    messenger.showSnackBar(SnackBar(content: Text(url.isEmpty ? '이미지를 지웠어요' : '시트에 이미지를 넣었어요')));
    return updated;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('시트에 저장하지 못했어요. ${friendlyError(e)}')));
    return null;
  }
}
