import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/db.dart';
import '../theme.dart';
import '../widgets.dart';
import 'scan_controller.dart';

/// 조회 결과 카드
class LookupCard extends StatelessWidget {
  const LookupCard({super.key, required this.result, this.onRegister, this.onEditImage, this.onEdit});

  /// 상품 정보(상품명 · 옵션 · 이미지) 고치기
  final ValueChanged<Product>? onEdit;
  final LookupResult? result;

  /// 상품 이미지를 눌렀을 때 (사진 찍기 · 앨범 · URL 로 이미지 넣기/바꾸기)
  final ValueChanged<Product>? onEditImage;

  /// 시트에 없는 바코드일 때 "상품 등록" 버튼
  final ValueChanged<String>? onRegister;

  @override
  Widget build(BuildContext context) {
    final r = result;
    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: r == null ? _empty() : (r.product == null ? _missing(r) : _found(r)),
    );
  }

  Widget _empty() => const SizedBox(
        height: 120,
        child: Center(
          child: Text('바코드를 스캔하면 상품 정보가 여기에 나와요',
              style: TextStyle(fontSize: 14, color: AppColors.sub)),
        ),
      );

  Widget _missing(LookupResult r) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('방금 스캔 · ${DateFormat('HH:mm').format(r.at)}',
              style: const TextStyle(fontSize: 12, color: AppColors.sub)),
          const Spacer(),
          const Tag('시트에 없음', fg: AppColors.amber, bg: AppColors.amberSoft),
        ]),
        const SizedBox(height: 12),
        Text(r.code, style: monoStyle(size: 18, color: AppColors.ink)),
        const SizedBox(height: 6),
        const Text('시트에 없는 바코드예요. 바로 등록하면 상품 탭에 추가돼요.',
            style: TextStyle(fontSize: 13, color: AppColors.sub2, height: 1.5)),
        if (onRegister != null) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => onRegister!(r.code),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('상품 등록'),
          ),
        ],
      ]);

  Widget _found(LookupResult r) {
    final p = r.product!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Text('방금 스캔 · ${DateFormat('HH:mm').format(r.at)}',
            style: const TextStyle(fontSize: 12, color: AppColors.sub)),
        const Spacer(),
        const Tag('시트에 있음', fg: AppColors.green, bg: AppColors.greenSoft, icon: Icons.check),
        if (onEdit != null) ...[
          const SizedBox(width: 4),
          TextButton.icon(
            onPressed: () => onEdit!(p),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('수정', style: TextStyle(fontSize: 13)),
          ),
        ],
      ]),
      const SizedBox(height: 12),
      Row(children: [
        if (onEditImage == null)
          ProductThumb(url: p.imageUrl)
        else
          Semantics(
            button: true,
            label: (p.imageUrl ?? '').isEmpty ? '이미지 넣기' : '이미지 바꾸기',
            child: GestureDetector(
              onTap: () => onEditImage!(p),
              child: Stack(clipBehavior: Clip.none, children: [
                ProductThumb(url: p.imageUrl),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.blue,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon((p.imageUrl ?? '').isEmpty ? Icons.add_a_photo_outlined : Icons.edit,
                        size: 14, color: Colors.white),
                  ),
                ),
              ]),
            ),
          ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.35)),
            if (p.option.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(p.option, style: const TextStyle(fontSize: 13, color: AppColors.sub)),
              ),
            const SizedBox(height: 6),
            SelectableText(p.barcode, style: monoStyle()),
          ]),
        ),
      ]),
      if (r.siblings.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Divider(height: 1, color: AppColors.divider),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(
            width: 64,
            child: Text('같은 상품', style: TextStyle(fontSize: 13, color: AppColors.sub)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final s in r.siblings.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${s.option.isEmpty ? '-' : s.option} · ', style: const TextStyle(fontSize: 13)),
                      TextSpan(text: s.barcode, style: monoStyle(size: 12)),
                    ]),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ]),
          ),
        ]),
      ],
    ]);
  }
}
