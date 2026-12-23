import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../providers.dart';
import '../theme.dart';
import '../widgets.dart';
import 'scan_controller.dart';

/// 검수할 상품 고르기 (검수 기준을 목록에서 정한다)
class VerifySelectView extends ConsumerStatefulWidget {
  const VerifySelectView({super.key});

  @override
  ConsumerState<VerifySelectView> createState() => _VerifySelectViewState();
}

class _VerifySelectViewState extends ConsumerState<VerifySelectView> {
  String _query = '';
  final _searchCtrl = TextEditingController();
  late Stream<List<Product>> _results = ref.read(databaseProvider).searchProducts('');

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _search(String q) => setState(() {
        _query = q;
        _results = ref.read(databaseProvider).searchProducts(_query);
      });

  @override
  Widget build(BuildContext context) {
    // 스캔으로 고르면 목록을 그 바코드로 좁혀서 골라진 상품이 바로 보이게 한다
    ref.listen<ScanState>(scanControllerProvider, (prev, next) {
      final p = next.pendingBaseline;
      if (p != null && next.pendingByScan && p.barcode != prev?.pendingBaseline?.barcode) {
        _searchCtrl.text = p.barcode;
        _search(p.barcode);
      }
    });
    final picked = ref.watch(scanControllerProvider.select((s) => s.pendingBaseline));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: AppCard(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('검수할 상품 고르기', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                SizedBox(height: 2),
                Text('라벨을 스캔하거나 목록에서 고르세요. 기준과 다른 바코드가 스캔되면 알려드려요',
                    style: TextStyle(fontSize: 12, color: AppColors.sub)),
              ]),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchCtrl,
              onChanged: _search,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                hintText: '상품명, 옵션, 바코드로 검색',
                hintStyle: const TextStyle(fontSize: 13, color: AppColors.sub),
                prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.sub),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '검색어 지우기',
                        icon: const Icon(Icons.close, size: 18, color: AppColors.sub),
                        onPressed: () {
                          _searchCtrl.clear();
                          _search('');
                        },
                      ),
                filled: true,
                fillColor: AppColors.soft,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: StreamBuilder<List<Product>>(
                stream: _results,
                builder: (context, snap) {
                  final items = snap.data ?? const <Product>[];
                  if (snap.hasData && items.isEmpty) {
                    return Center(
                      child: Text(_query.isEmpty ? '시트에서 불러온 상품이 없어요' : '"$_query"에 맞는 상품이 없어요',
                          style: const TextStyle(color: AppColors.sub, fontSize: 13)),
                    );
                  }
                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 2),
                    itemBuilder: (context, i) => _ProductRow(
                      product: items[i],
                      selected: items[i].barcode == picked?.barcode,
                      onTap: () => ref.read(scanControllerProvider.notifier).pickPending(items[i]),
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: FilledButton(
          onPressed: picked == null
              ? null
              : () => ref.read(scanControllerProvider.notifier).chooseBaseline(picked),
          // 고른 상품이 무엇인지 알 수 있게 상품명(윗줄)과 옵션(아랫줄)을 함께 보여 준다
          style: picked != null && picked.option.isNotEmpty
              ? FilledButton.styleFrom(minimumSize: const Size.fromHeight(58))
              : null,
          child: picked == null
              ? const Text('상품을 골라주세요')
              : picked.option.isEmpty
                  ? Text('${picked.name} 검수 시작', maxLines: 1, overflow: TextOverflow.ellipsis)
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                        picked.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xDDFFFFFF)),
                      ),
                      const SizedBox(height: 1),
                      Text('${picked.option} · 검수 시작', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
        ),
      ),
    ]);
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product, required this.selected, required this.onTap});
  final Product product;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: selected ? AppColors.selected : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(children: [
                ProductThumb(url: product.imageUrl, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    Text.rich(
                      TextSpan(children: [
                        if (product.option.isNotEmpty) TextSpan(text: '${product.option} · '),
                        TextSpan(text: product.barcode, style: monoStyle(size: 12, color: AppColors.sub)),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.sub),
                    ),
                  ]),
                ),
                Icon(
                  selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: selected ? AppColors.blue : const Color(0xFFA9AFA6),
                  size: 20,
                ),
              ]),
            ),
          ),
        ),
      );
}
