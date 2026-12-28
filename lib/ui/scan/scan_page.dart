import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config.dart';
import '../../providers.dart';
import '../theme.dart';
import '../widgets.dart';
import '../../data/db.dart';
import 'lookup_card.dart';
import 'product_image.dart';
import 'register_product_page.dart';
import 'scan_controller.dart';
import 'verify_panel.dart';
import 'verify_select_view.dart';
import 'viewfinder.dart';

/// 스캔 탭: 조회 / 검수
class ScanPage extends ConsumerStatefulWidget {
  const ScanPage({super.key});

  @override
  ConsumerState<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends ConsumerState<ScanPage> {
  /// 조회 · 검수 고르기 · 검수 화면이 모두 같은 key 의 카메라를 쓴다.
  /// 화면마다 카메라를 새로 만들면 이전 카메라가 꺼지기 전에 새 카메라가 켜지려다
  /// iOS 에서 "카메라를 열 수 없어요" 오류가 난다 (릴리즈 모드에서만 드러남).
  static const _cameraKey = ValueKey('scan-camera');

  final _hidBuffer = StringBuffer();
  DateTime _hidLast = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  /// 블루투스(HID) 스캐너는 키보드처럼 글자를 보내고 마지막에 Enter 를 보낸다.
  bool _onKey(KeyEvent event) {
    final bt = ref.read(settingsProvider).value?.bluetooth ?? false;
    if (!bt || event is! KeyDownEvent) return false;
    // 검색창 등 글 입력 중이면 건드리지 않는다
    if (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false;
    }
    // 검수 기준 고르기 화면에서도 받는다 (스캔한 바코드를 기준으로 쓴다)
    if (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final code = _hidBuffer.toString();
      _hidBuffer.clear();
      // 스캐너는 사람이 방아쇠를 당길 때마다 보내므로 중복 판정 없이 처리
      if (code.isNotEmpty) ref.read(scanControllerProvider.notifier).handleCode(code, manual: true);
      return true;
    }
    final ch = event.character;
    if (ch != null && ch.length == 1 && ch.codeUnitAt(0) >= 0x20) {
      // Enter 없이 끊긴 이전 입력 조각이 다음 바코드 앞에 붙지 않게 한다
      final now = DateTime.now();
      if (now.difference(_hidLast) > AppConfig.hidCharGap) _hidBuffer.clear();
      _hidLast = now;
      _hidBuffer.write(ch);
      return true;
    }
    return false;
  }

  /// 스캔 없이 바코드 번호를 입력해서 등록 (쿠팡에서 발급받은 번호)
  Future<void> _registerNew() async {
    final p = await Navigator.of(context).push<Product>(
      MaterialPageRoute(builder: (_) => const RegisterProductPage()),
    );
    if (p != null) await ref.read(scanControllerProvider.notifier).showRegistered(p);
  }

  Future<void> _register(String code) async {
    final p = await Navigator.of(context).push<Product>(
      MaterialPageRoute(builder: (_) => RegisterProductPage(barcode: code)),
    );
    if (p != null) await ref.read(scanControllerProvider.notifier).showRegistered(p);
  }

  /// 검수 기준으로 스캔한 바코드가 시트 상품 목록에 없을 때
  Future<void> _showRejectedBaseline(String code) async {
    await showAppDialog(
      context,
      icon: Icons.error_outline,
      tone: AppColors.red,
      toneSoft: AppColors.redSoft,
      title: '사용할 수 없는 기준 바코드예요',
      body: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: AppColors.redSoft, borderRadius: BorderRadius.circular(10)),
        child: Text(code, textAlign: TextAlign.center, style: monoStyle(size: 15, color: AppColors.red)),
      ),
      message: '시트 상품 목록에 없는 바코드라 검수 기준으로 쓸 수 없어요.\n목록에서 상품을 고르거나 다른 라벨을 스캔해 주세요.',
    );
    if (mounted) ref.read(scanControllerProvider.notifier).dismissRejectedBaseline();
  }

  Future<void> _editProduct(Product p) async {
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute(builder: (_) => RegisterProductPage(barcode: p.barcode, existing: p)),
    );
    final ctrl = ref.read(scanControllerProvider.notifier);
    switch (result) {
      case Product updated:
        await ctrl.showRegistered(updated);
      case ProductDeleted(:final barcode):
        ctrl.showDeleted(barcode);
    }
  }

  Future<void> _editImage(Product p) async {
    final updated = await editProductImage(context, ref, p);
    if (updated != null) await ref.read(scanControllerProvider.notifier).showRegistered(updated);
  }

  Future<void> _manualInput() async {
    final code = await showAppInputDialog(
      context,
      icon: Icons.keyboard_outlined,
      title: '바코드 직접 입력',
      message: '라벨이 안 읽힐 때 바코드 숫자·문자를 입력해 주세요.',
      hint: '예: 8809938511266',
      // 자동 수정 · 추천 단어가 끼어들지 않는 키보드
      keyboardType: TextInputType.visiblePassword,
      monospace: true,
      validator: (v) => v.isEmpty ? '바코드를 입력해 주세요' : null,
    );
    if (code != null && code.isNotEmpty) {
      await ref.read(scanControllerProvider.notifier).handleCode(code, manual: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scan = ref.watch(scanControllerProvider);
    final ctrl = ref.read(scanControllerProvider.notifier);
    ref.listen<String?>(scanControllerProvider.select((s) => s.rejectedBaselineCode), (prev, next) {
      if (next != null && prev == null) _showRejectedBaseline(next);
    });

    final List<Widget> body;
    if (scan.mode == ScanMode.lookup) {
      body = [
        Viewfinder(
          key: _cameraKey,
          hint: '바코드를 프레임 안에 맞춰주세요',
          onCode: ctrl.handleCode,
          showTools: true,
          onManualInput: _manualInput,
        ),
        LookupCard(result: scan.lookup, onRegister: _register, onEditImage: _editImage, onEdit: _editProduct),
      ];
    } else if (scan.baseline == null) {
      // 검색창에 입력 중(키보드가 올라옴)이면 목록이 보이도록 카메라를 접는다
      final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
      body = [
        if (!typing)
          Viewfinder(
            key: _cameraKey,
            height: 190,
            hint: '기준 상품의 바코드를 스캔하세요',
            onCode: ctrl.handleCode,
          ),
        const Expanded(child: VerifySelectView()),
      ];
    } else {
      body = [
        Viewfinder(
          key: _cameraKey,
          height: scan.isFailed ? 240 : 260,
          hint: scan.isFailed ? '스캔이 잠시 멈췄어요' : '같은 상품을 계속 스캔하세요',
          failed: scan.isFailed,
          onCode: ctrl.handleCode,
          // 라벨이 구겨지거나 젖어서 카메라로 안 읽힐 때를 위해 검수에도 직접 입력 제공
          showTools: !scan.isFailed,
          onManualInput: _manualInput,
        ),
        Expanded(child: VerifyPanel(state: scan)),
      ];
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHeader(
        title: '스캔',
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (scan.mode == ScanMode.lookup) ...[
            OutlinedButton.icon(
              onPressed: _registerNew,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('상품 등록'),
            ),
            const SizedBox(width: 8),
          ],
          const SheetStatusPill(),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Segmented<ScanMode>(
          items: const [(ScanMode.lookup, '조회'), (ScanMode.verify, '검수')],
          value: scan.mode,
          onChanged: ctrl.setMode,
        ),
      ),
      ...body,
    ]);
  }
}
