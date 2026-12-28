import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../config.dart';
import '../../data/auth.dart';
import '../../data/db.dart';
import '../../providers.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_image.dart';

/// 상품 수정 화면에서 상품을 지웠을 때 돌려주는 값
class ProductDeleted {
  const ProductDeleted(this.barcode);
  final String barcode;
}

/// 시트에 없는 바코드를 상품 탭에 등록한다. 등록하면 [Product] 를 돌려준다.
/// [existing] 을 주면 그 상품의 상품명 · 옵션 · 이미지를 고치는 화면이 된다.
/// [barcode] 를 비워 두면 바코드도 입력받는다 (쿠팡에서 발급받은 번호를 붙여 넣어 등록).
class RegisterProductPage extends ConsumerStatefulWidget {
  const RegisterProductPage({super.key, this.barcode = '', this.existing});
  final String barcode;
  final Product? existing;

  bool get isEdit => existing != null;

  /// 바코드를 스캔하지 않고 등록 화면을 연 경우 (바코드 입력칸을 보여 준다)
  bool get asksBarcode => !isEdit && barcode.isEmpty;

  @override
  ConsumerState<RegisterProductPage> createState() => _RegisterProductPageState();
}

class _RegisterProductPageState extends ConsumerState<RegisterProductPage> {
  final _form = GlobalKey<FormState>();
  TextEditingController? _name; // Autocomplete 가 만든 컨트롤러
  late final _barcode = TextEditingController(text: widget.barcode);
  late final _option = TextEditingController(text: widget.existing?.option ?? '');
  late final _image = TextEditingController(text: widget.existing?.imageUrl ?? '');
  List<String> _names = const [];
  bool _saving = false;
  bool _uploading = false;
  String? _error;

  Future<void> _pickImage(ImageSource source) async {
    setState(() => _uploading = true);
    final code = _normalizeBarcode(_barcode.text);
    final url = await pickAndUploadImage(context, ref, barcode: code.isEmpty ? 'product' : code, source: source);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      if (url != null) _image.text = url;
    });
  }

  @override
  void initState() {
    super.initState();
    ref.read(databaseProvider).productNames().then((v) {
      if (mounted) setState(() => _names = v);
    });
  }

  /// 붙여 넣은 번호의 공백 · 줄바꿈을 없앤다. (쿠팡 바코드 "s0038…" 처럼 소문자로 들어오면 대문자로)
  static String _normalizeBarcode(String raw) {
    final v = raw.replaceAll(RegExp(r'\s'), '');
    return RegExp(r'^s\d{13}$').hasMatch(v) ? v.toUpperCase() : v;
  }

  @override
  void dispose() {
    _barcode.dispose();
    _option.dispose();
    _image.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final sync = ref.read(syncServiceProvider);
    final name = _name!.text.trim(), option = _option.text.trim(), image = _image.text.trim();
    final barcode = widget.asksBarcode ? _normalizeBarcode(_barcode.text) : widget.barcode;
    if (widget.asksBarcode) {
      // 이미 있는 바코드를 다시 등록하지 않게 (휴대폰에 불러 둔 상품 목록 기준)
      final dup = await ref.read(databaseProvider).productByBarcode(barcode);
      if (dup != null) {
        setState(() {
          _saving = false;
          _error = '이미 시트에 있는 바코드예요: ${AppConfig.labelName(dup.name, dup.option)}';
        });
        return;
      }
    }
    Future<Product> register() => widget.isEdit
        ? sync.updateProduct(widget.existing!, name: name, option: option, imageUrl: image)
        : sync.registerProduct(
            barcode: barcode,
            name: name,
            option: option,
            imageUrl: image.isEmpty ? null : image,
          );
    try {
      Product p;
      try {
        p = await register();
      } on NeedsAuthorization {
        await ref.read(authServiceProvider).reauthorize();
        p = await register();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(widget.isEdit ? '시트의 상품 정보를 고쳤어요' : '시트에 상품을 등록했어요')));
      Navigator.of(context).pop(p);
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final p = widget.existing!;
    final ok = await showAppDialog(
      context,
      icon: Icons.delete_outline,
      tone: AppColors.red,
      toneSoft: AppColors.redSoft,
      title: '상품을 삭제할까요?',
      body: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          ProductThumb(url: p.imageUrl, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              if (p.option.isNotEmpty)
                Text(p.option,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.sub)),
              Text(p.barcode, style: monoStyle(size: 12, color: AppColors.sub)),
            ]),
          ),
        ]),
      ),
      message: '시트의 상품 탭에서 이 행이 지워지고 라벨 프린터에서도 사라져요. 되돌릴 수 없어요.\n'
          '드라이브에 올린 사진과 스캔 기록은 남아요.',
      cancelLabel: '취소',
      confirmLabel: '삭제',
      destructive: true,
    );
    if (ok != true || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    final sync = ref.read(syncServiceProvider);
    try {
      try {
        await sync.deleteProduct(p);
      } on NeedsAuthorization {
        await ref.read(authServiceProvider).reauthorize();
        await sync.deleteProduct(p);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('시트에서 상품을 삭제했어요')));
      Navigator.of(context).pop(ProductDeleted(p.barcode));
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _deco(String hint) => InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: AppColors.sub),
        filled: true,
        fillColor: AppColors.soft,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      );

  Widget _label(String text, {bool required = false}) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: text),
          if (required) const TextSpan(text: ' *', style: TextStyle(color: AppColors.red)),
        ]), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.sub)),
      );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    final hasImageColumn = (settings?.column('image') ?? '').isNotEmpty;
    final hasOptionColumn = (settings?.column('option') ?? '').isNotEmpty;
    final labelColumn = settings?.column('label') ?? '';
    final fillsLabel = labelColumn.isNotEmpty && labelColumn != settings?.column('name');

    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                OutlinedButton.icon(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.chevron_left, size: 18),
                  label: const Text('스캔', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 10),
                Text(widget.isEdit ? '상품 수정' : '상품 등록', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
              ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), children: [
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (widget.asksBarcode) ...[
                      Text.rich(
                        const TextSpan(children: [
                          TextSpan(text: '바코드'),
                          TextSpan(text: ' *', style: TextStyle(color: AppColors.red)),
                        ]),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.sub),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _barcode,
                        autofocus: true,
                        // 자동 수정 · 추천 단어가 끼어들지 않는 키보드
                        keyboardType: TextInputType.visiblePassword,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        style: monoStyle(size: 17, color: AppColors.ink),
                        decoration: _deco('예: S0038159167725').copyWith(
                          suffixIcon: IconButton(
                            tooltip: '붙여넣기',
                            icon: const Icon(Icons.content_paste, size: 20, color: AppColors.sub),
                            onPressed: () async {
                              final data = await Clipboard.getData(Clipboard.kTextPlain);
                              final t = data?.text;
                              if (t != null && t.trim().isNotEmpty) _barcode.text = _normalizeBarcode(t);
                            },
                          ),
                        ),
                        validator: (v) {
                          final code = _normalizeBarcode(v ?? '');
                          if (code.isEmpty) return '바코드를 입력해 주세요';
                          return null;
                        },
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text('쿠팡에서 발급받은 바코드 번호를 붙여 넣으세요. 띄어쓰기는 자동으로 빠져요.',
                            style: TextStyle(fontSize: 12, color: AppColors.sub)),
                      ),
                    ] else ...[
                      const Text('바코드', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.sub)),
                      const SizedBox(height: 6),
                      SelectableText(widget.barcode, style: monoStyle(size: 18, color: AppColors.ink)),
                    ],

                    _label('상품명', required: true),
                    Autocomplete<String>(
                      initialValue: TextEditingValue(text: widget.existing?.name ?? ''),
                      optionsBuilder: (v) {
                        final q = v.text.trim();
                        if (q.isEmpty) return const Iterable<String>.empty();
                        return _names.where((n) => n.contains(q)).take(8);
                      },
                      fieldViewBuilder: (context, controller, focusNode, onSubmit) {
                        _name = controller;
                        return TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          textInputAction: TextInputAction.next,
                          decoration: _deco('예: 그린유니언 레인코트'),
                          validator: (v) => (v == null || v.trim().isEmpty) ? '상품명을 입력해 주세요' : null,
                          onFieldSubmitted: (_) => onSubmit(),
                        );
                      },
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('기존 상품의 새 옵션이면 목록에서 같은 상품명을 골라 주세요.',
                          style: TextStyle(fontSize: 12, color: AppColors.sub)),
                    ),

                    if (hasOptionColumn) ...[
                      _label('옵션'),
                      TextFormField(
                        controller: _option,
                        textInputAction: TextInputAction.next,
                        decoration: _deco('예: L 1개 그레이'),
                      ),
                    ],

                    if (hasImageColumn) ...[
                      _label('이미지'),
                      Row(children: [
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _image,
                          builder: (context, v, _) => ProductThumb(url: v.text, size: 64),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            OutlinedButton.icon(
                              onPressed: _saving || _uploading ? null : () => _pickImage(ImageSource.camera),
                              icon: const Icon(Icons.photo_camera_outlined, size: 18),
                              label: const Text('사진 찍기'),
                            ),
                            const SizedBox(height: 6),
                            OutlinedButton.icon(
                              onPressed: _saving || _uploading ? null : () => _pickImage(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_outlined, size: 18),
                              label: const Text('앨범에서 고르기'),
                            ),
                          ]),
                        ),
                      ]),
                      const Padding(
                        padding: EdgeInsets.only(top: 6, bottom: 6),
                        child: Text('사진은 내 구글 드라이브에 올라가고, 아래에 주소가 자동으로 들어가요. 주소를 직접 넣어도 돼요.',
                            style: TextStyle(fontSize: 12, color: AppColors.sub)),
                      ),
                      TextFormField(
                        controller: _image,
                        keyboardType: TextInputType.url,
                        decoration: _deco('이미지 URL (없으면 비워 두세요)'),
                        validator: (v) {
                          final t = v?.trim() ?? '';
                          if (t.isEmpty) return null;
                          final u = Uri.tryParse(t);
                          return (u != null && (u.scheme == 'https' || u.scheme == 'http')) ? null : 'http(s) 주소를 넣어 주세요';
                        },
                      ),
                    ],
                  ]),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_error!, style: const TextStyle(color: AppColors.red, fontSize: 13)),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: Column(children: [
                Text(
                    widget.isEdit
                        ? '"${settings?.productTab ?? ''}" 탭에서 이 바코드 행을 고쳐요. '
                            '${fillsLabel ? '"$labelColumn" 열도 "상품명 / 옵션"으로 바뀌어 ' : ''}라벨 프린터에도 반영돼요.'
                        : '"${settings?.productTab ?? ''}" 탭 맨 아래에 추가돼요. '
                            '${fillsLabel ? '"$labelColumn" 열에는 "상품명 / 옵션"으로 들어가 ' : ''}라벨 프린터에서도 바로 보여요.',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.sub)),
                const SizedBox(height: 6),
                FilledButton(
                  onPressed: _saving || _uploading ? null : _save,
                  child: Text(_saving
                      ? (widget.isEdit ? '저장하는 중…' : '등록하는 중…')
                      : (widget.isEdit ? '시트에 저장' : '시트에 등록')),
                ),
                if (widget.isEdit)
                  TextButton.icon(
                    onPressed: _saving || _uploading ? null : _delete,
                    style: TextButton.styleFrom(foregroundColor: AppColors.red),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('상품 삭제'),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
