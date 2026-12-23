import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../providers.dart';
import 'theme.dart';

/// 흰 카드 (라벨 프린터 목업의 섹션 카드)
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.margin});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: child,
      );
}

/// 화면 위쪽 제목 줄
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        child: Row(children: [
          Expanded(
            child: Text(title,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
          ),
          ?trailing,
        ]),
      );
}

/// "시트 연결됨 · 198개" 표시
class SheetStatusPill extends ConsumerWidget {
  const SheetStatusPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(productCountProvider).value ?? 0;
    final ready = ref.watch(settingsProvider).value?.isSheetReady ?? false;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: ready ? AppColors.greenDot : AppColors.red,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(ready ? '시트 연결됨' : '시트 없음', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        if (ready) ...[
          const SizedBox(width: 6),
          Text('$count개', style: const TextStyle(fontSize: 13, color: AppColors.sub)),
        ],
      ]),
    );
  }
}

/// 연한 배경 배지 (일치 / 불일치 / 시트에 있음 …)
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, required this.fg, required this.bg, this.icon});
  final String text;
  final Color fg;
  final Color bg;
  final IconData? icon;

  factory Tag.forKind(LogKind kind) => switch (kind) {
        LogKind.ok => const Tag('일치', fg: AppColors.green, bg: AppColors.greenSoft),
        LogKind.fail => const Tag('불일치', fg: AppColors.red, bg: AppColors.redSoft),
        LogKind.lookup => const Tag('조회', fg: AppColors.sub2, bg: AppColors.soft),
        LogKind.missing => const Tag('없음', fg: AppColors.amber, bg: AppColors.amberSoft),
      };

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
        ]),
      );
}

/// 회색 바탕 위 흰 버튼 형태의 전환 버튼
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.items, required this.value, required this.onChanged, this.dense = false});
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;
  final bool dense;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: dense ? AppColors.soft : AppColors.segment,
          borderRadius: BorderRadius.circular(dense ? 8 : 10),
        ),
        child: Row(children: [
          for (final (v, label) in items)
            Expanded(
              child: Semantics(
                selected: v == value,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: dense ? 34 : 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: v == value ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(dense ? 6 : 8),
                      boxShadow: v == value && !dense
                          ? const [BoxShadow(color: Color(0x14000000), blurRadius: 2, offset: Offset(0, 1))]
                          : null,
                    ),
                    child: Text(label,
                        style: TextStyle(
                          fontSize: dense ? 13 : 14,
                          fontWeight: v == value ? FontWeight.w700 : FontWeight.w500,
                          color: v == value ? AppColors.ink : AppColors.sub2,
                        )),
                  ),
                ),
              ),
            ),
        ]),
      );
}

final _driveId = RegExp(r'(?:/file/d/|/d/|[?&]id=)([A-Za-z0-9_-]{20,})');

/// 시트의 이미지 칸 값을 앱이 그림으로 불러올 수 있는 주소로 바꾼다.
///
/// 구글 드라이브 공유 링크(…/file/d/ID/view, …/open?id=ID, …/uc?id=ID)는 그림이 아니라
/// 미리보기 웹페이지라서, 파일 ID 를 꺼내 썸네일 주소로 바꾼다.
/// (파일이 "링크가 있는 모든 사용자"에게 공유돼 있어야 로그인 없이 불러올 수 있다)
String? imageSource(String? raw) {
  final url = raw?.trim() ?? '';
  if (url.isEmpty) return null;
  final uri = Uri.tryParse(url);
  final host = uri?.host ?? '';
  if (host == 'drive.google.com' || host == 'docs.google.com') {
    final m = _driveId.firstMatch(url);
    if (m != null) return 'https://drive.google.com/thumbnail?id=${m.group(1)}&sz=w400';
  }
  return url;
}

/// 상품 이미지 (시트의 이미지 URL 열). 없으면 회색 칸.
class ProductThumb extends StatelessWidget {
  const ProductThumb({super.key, required this.url, this.size = 88});
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.soft,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(size > 60 ? 10 : 8),
      ),
      child: Icon(Icons.image_outlined, color: AppColors.sub, size: size * 0.35),
    );
    final src = imageSource(url);
    if (src == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size > 60 ? 10 : 8),
      child: Image.network(
        src,
        width: size,
        height: size,
        // 화면에 그릴 크기로만 디코딩한다 (800px 원본을 44px 칸에 통째로 풀지 않게)
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
        loadingBuilder: (c, child, progress) => progress == null ? child : placeholder,
      ),
    );
  }
}

/// 설정 화면 등의 "이름 — 값" 한 줄
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.mono = false, this.onTap, this.last = false});
  final String label;
  final String value;
  final bool mono;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          decoration: BoxDecoration(
            border: last ? null : const Border(bottom: BorderSide(color: AppColors.divider)),
          ),
          child: Row(children: [
            Text(label, style: const TextStyle(fontSize: 14, color: AppColors.sub)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: mono ? monoStyle(size: 13, color: AppColors.ink) : const TextStyle(fontSize: 14),
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.sub),
            ],
          ]),
        ),
      );
}

void showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(error))));
}

String friendlyError(Object e) {
  final s = e.toString();
  if (s.contains('SocketException') || s.contains('ClientException')) {
    return '인터넷에 연결되지 않았어요. 기록은 저장해 두었다가 나중에 보낼게요.';
  }
  if (e is FormatException) return e.message;
  return s.replaceFirst('Exception: ', '');
}

/// 앱 공용 팝업 틀: 둥근 흰 창, 위에 동그란 아이콘, 제목, 내용, 아래 버튼 줄.
class _DialogFrame extends StatelessWidget {
  const _DialogFrame({
    required this.title,
    required this.badge,
    this.content = const [],
    this.buttons,
  });

  final String title;

  /// 제목 위 동그라미 안에 들어갈 것 (아이콘 또는 진행 표시)
  final Widget badge;
  final List<Widget> content;
  final Widget? buttons;

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: badge),
              const SizedBox(height: 14),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
              ...content,
              if (buttons != null) ...[const SizedBox(height: 22), buttons!],
            ]),
          ),
        ),
      );
}

Widget _iconBadge(IconData icon, Color tone, Color toneSoft) => Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(color: toneSoft, shape: BoxShape.circle),
      child: Icon(icon, color: tone, size: 26),
    );

/// [취소] [확인] 을 같은 크기로 나란히. 취소가 없으면 확인 하나가 꽉 차게.
Widget _dialogButtons({
  required String confirmLabel,
  required VoidCallback onConfirm,
  String? cancelLabel,
  VoidCallback? onCancel,
  bool destructive = false,
}) =>
    Row(children: [
      if (cancelLabel != null) ...[
        Expanded(
          child: OutlinedButton(
            onPressed: onCancel,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            child: Text(cancelLabel),
          ),
        ),
        const SizedBox(width: 10),
      ],
      Expanded(
        child: FilledButton(
          onPressed: onConfirm,
          style: destructive ? FilledButton.styleFrom(backgroundColor: AppColors.red) : null,
          child: Text(confirmLabel),
        ),
      ),
    ]);

/// 앱 공용 확인 창: 아이콘 · 제목 · 내용 · (취소) [확인] 버튼을 같은 크기로 나란히.
/// 확인을 누르면 true, 취소하거나 바깥을 누르면 false/null.
Future<bool?> showAppDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  Widget? body,
  String? message,
  String confirmLabel = '확인',
  String? cancelLabel,
  Color tone = AppColors.blue,
  Color toneSoft = AppColors.blueSoft,
  bool destructive = false,
}) =>
    showDialog<bool>(
      context: context,
      builder: (context) => _DialogFrame(
        title: title,
        badge: _iconBadge(icon, tone, toneSoft),
        content: [
          if (body != null) ...[const SizedBox(height: 14), body],
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.sub, height: 1.5)),
          ],
        ],
        buttons: _dialogButtons(
          confirmLabel: confirmLabel,
          onConfirm: () => Navigator.pop(context, true),
          cancelLabel: cancelLabel,
          onCancel: () => Navigator.pop(context, false),
          destructive: destructive,
        ),
      ),
    );

/// 앱 공용 입력 창: 아이콘 · 제목 · 설명 · 입력칸 · [취소] [확인].
/// 확인하면 앞뒤 공백을 뺀 값, 취소하면 null. [validator] 가 문구를 돌려주면 입력칸 아래에 보여 주고 닫지 않는다.
Future<String?> showAppInputDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? message,
  String hint = '',
  String initial = '',
  TextInputType keyboardType = TextInputType.text,
  bool monospace = false,
  String? Function(String value)? validator,
  String confirmLabel = '확인',
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _InputDialog(
        icon: icon,
        title: title,
        message: message,
        hint: hint,
        initial: initial,
        keyboardType: keyboardType,
        monospace: monospace,
        validator: validator,
        confirmLabel: confirmLabel,
      ),
    );

class _InputDialog extends StatefulWidget {
  const _InputDialog({
    required this.icon,
    required this.title,
    required this.message,
    required this.hint,
    required this.initial,
    required this.keyboardType,
    required this.monospace,
    required this.validator,
    required this.confirmLabel,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String hint;
  final String initial;
  final TextInputType keyboardType;
  final bool monospace;
  final String? Function(String value)? validator;
  final String confirmLabel;

  @override
  State<_InputDialog> createState() => _InputDialogState();
}

class _InputDialogState extends State<_InputDialog> {
  late final _c = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _c.text.trim();
    final err = widget.validator?.call(v);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => _DialogFrame(
        title: widget.title,
        badge: _iconBadge(widget.icon, AppColors.blue, AppColors.blueSoft),
        content: [
          if (widget.message != null) ...[
            const SizedBox(height: 8),
            Text(widget.message!,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.sub, height: 1.5)),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _c,
            autofocus: true,
            keyboardType: widget.keyboardType,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            style: widget.monospace ? monoStyle(size: 16, color: AppColors.ink) : const TextStyle(fontSize: 15),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              isDense: true,
              hintText: widget.hint,
              hintStyle: const TextStyle(fontSize: 14, color: AppColors.sub),
              errorText: _error,
              filled: true,
              fillColor: AppColors.soft,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.blue, width: 1.5),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.red),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.red, width: 1.5),
              ),
            ),
          ),
        ],
        buttons: _dialogButtons(
          confirmLabel: widget.confirmLabel,
          onConfirm: _submit,
          cancelLabel: '취소',
          onCancel: () => Navigator.pop(context),
        ),
      );
}

/// 진행 중 표시 (닫을 수 없음). 끝나면 호출한 쪽에서 루트 내비게이터로 pop 한다.
void showAppProgress(BuildContext context, {required String title, String? message}) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: _DialogFrame(
        title: title,
        badge: Container(
          width: 52,
          height: 52,
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(color: AppColors.blueSoft, shape: BoxShape.circle),
          child: const CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.blue),
        ),
        content: [
          if (message != null) ...[
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.sub, height: 1.5)),
          ],
        ],
      ),
    ),
  );
}
