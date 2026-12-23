import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme.dart';
import 'scan_controller.dart';

/// 검수 중 화면 아래쪽 (일치 / 불일치 배너, 단계, 버튼)
class VerifyPanel extends ConsumerWidget {
  const VerifyPanel({super.key, required this.state});
  final ScanState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(scanControllerProvider.notifier);
    final base = state.baseline!;
    final failed = state.isFailed;
    final baseLabel = [base.name, if (base.option.isNotEmpty) base.option].join(' · ');

    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), children: [
      if (failed)
        const _Banner(ok: false)
      else if (state.lastOkCode != null)
        const _Banner(ok: true)
      else
        const _Waiting(),
      const SizedBox(height: 10),
      _Step(
        n: 1,
        ok: true,
        title: '검수 기준 · 목록에서 선택',
        sub: baseLabel,
        code: base.barcode,
        action: OutlinedButton(
          onPressed: ctrl.clearBaseline,
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 10)),
          child: const Text('바꾸기', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ),
      if (failed) ...[
        const SizedBox(height: 8),
        _Step(
          n: 2,
          ok: false,
          title: '방금 스캔',
          sub: state.failProduct == null
              ? '시트에 없는 바코드예요'
              : '${state.failProduct!.option.isEmpty ? state.failProduct!.name : state.failProduct!.option} 라벨이에요',
          code: state.failCode!,
          codeColor: AppColors.red,
          extra: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('기준 바코드', style: TextStyle(fontSize: 12, color: AppColors.sub)),
              const SizedBox(height: 1),
              Text.rich(TextSpan(children: [
                TextSpan(text: base.barcode, style: monoStyle(color: AppColors.ink)),
                if (base.option.isNotEmpty)
                  TextSpan(text: ' · ${base.option}', style: const TextStyle(fontSize: 13, color: AppColors.sub)),
              ])),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            flex: 10,
            child: OutlinedButton(
              onPressed: () => ctrl.resolveFail(record: true),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: const Text('기록하고 넘기기', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 13,
            child: FilledButton.icon(
              onPressed: () => ctrl.resolveFail(record: false),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('라벨 다시 스캔'),
            ),
          ),
        ]),
      ] else if (state.lastOkCode != null) ...[
        const SizedBox(height: 8),
        _Step(n: 2, ok: true, title: '방금 스캔', sub: '기준과 같은 상품', code: state.lastOkCode!),
      ],
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Text.rich(TextSpan(style: const TextStyle(fontSize: 14), children: [
          const TextSpan(text: '이번 작업  '),
          TextSpan(
            text: '일치 ${state.okCount}',
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.green),
          ),
          const TextSpan(text: ' · '),
          TextSpan(
            text: '불일치 ${state.failCount}',
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.red),
          ),
        ])),
      ),
    ]);
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.ok});
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.green : AppColors.red;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Icon(ok ? Icons.check : Icons.close, color: color, size: 28, weight: 700),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ok ? '일치' : '불일치',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, height: 1.2)),
              const SizedBox(height: 2),
              Text(ok ? '라벨이 올바르게 붙었어요' : '라벨을 떼고 맞는 라벨을 붙여주세요',
                  style: const TextStyle(color: Colors.white, fontSize: 14)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: const Row(children: [
          Icon(Icons.qr_code_scanner, color: AppColors.blue, size: 28),
          SizedBox(width: 14),
          Expanded(
            child: Text('라벨을 붙인 상품을 하나씩 스캔하세요',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ]),
      );
}

class _Step extends StatelessWidget {
  const _Step({
    required this.n,
    required this.ok,
    required this.title,
    required this.sub,
    required this.code,
    this.codeColor = AppColors.mono,
    this.action,
    this.extra,
  });

  final int n;
  final bool ok;
  final String title;
  final String sub;
  final String code;
  final Color codeColor;
  final Widget? action;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final fg = ok ? AppColors.green : AppColors.red;
    final bg = ok ? AppColors.greenSoft : AppColors.redSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: ok ? null : Border.all(color: AppColors.red, width: 2),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Text('$n', style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 12, color: AppColors.sub)),
            const SizedBox(height: 1),
            Text(sub, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(code, style: monoStyle(color: codeColor)),
            ?extra,
          ]),
        ),
        const SizedBox(width: 8),
        action ?? Icon(ok ? Icons.check : Icons.close, color: fg, size: 20, semanticLabel: ok ? '확인됨' : '불일치'),
      ]),
    );
  }
}
