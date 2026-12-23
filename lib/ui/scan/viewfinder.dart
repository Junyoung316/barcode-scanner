import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../config.dart';
import '../theme.dart';

final _activeViewfinders = <_ViewfinderState>{};

/// 바코드 스캔 카메라를 잠시 끄고 [fn] 을 실행한 뒤 다시 켠다.
/// 사진 찍기(image_picker)처럼 다른 화면이 카메라를 써야 할 때 쓴다. 한 번에 한 곳만 카메라를 쓸 수 있다.
Future<T> withScannerPaused<T>(Future<T> Function() fn) async {
  final states = _activeViewfinders.toList();
  for (final s in states) {
    await s._pause();
  }
  try {
    return await fn();
  } finally {
    for (final s in states) {
      if (s.mounted) await s._resume();
    }
  }
}

/// 카메라 화면 + 스캔 프레임. 컨트롤러는 이 위젯이 직접 만들고 정리한다.
class Viewfinder extends StatefulWidget {
  const Viewfinder({
    super.key,
    required this.onCode,
    required this.hint,
    this.height,
    this.failed = false,
    this.showTools = false,
    this.onManualInput,
  });

  final ValueChanged<String> onCode;
  final String hint;

  /// null 이면 남은 공간을 다 쓴다.
  final double? height;

  /// 검수 불일치 상태 (빨간 프레임, 스캔 멈춤)
  final bool failed;
  final bool showTools;
  final VoidCallback? onManualInput;

  @override
  State<Viewfinder> createState() => _ViewfinderState();
}

class _ViewfinderState extends State<Viewfinder> with WidgetsBindingObserver {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.code128, BarcodeFormat.upcA],
    detectionSpeed: DetectionSpeed.normal,
  );
  bool _torch = false;

  /// 앱이 앞에 나와 있는지. 아니면 카메라 영역을 검은 화면으로 덮는다.
  bool _foreground =
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  /// 한동안 스캔이 없어서 카메라를 꺼 둔 상태 (눌러서 다시 켠다)
  bool _sleeping = false;
  Timer? _idle;

  /// 사진 찍기 등으로 잠시 카메라를 비켜 준 상태
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activeViewfinders.add(this);
    _kickIdle();
  }

  /// 스캔이나 터치가 있을 때마다 절전 타이머를 다시 잰다.
  void _kickIdle() {
    _idle?.cancel();
    if (_sleeping || _paused || !_foreground) return;
    _idle = Timer(AppConfig.cameraIdleTimeout, _sleep);
  }

  Future<void> _sleep() async {
    if (!mounted || _sleeping) return;
    setState(() {
      _sleeping = true;
      _torch = false;
    });
    await _stopCamera();
  }

  Future<void> _wake() async {
    if (!mounted || !_sleeping) return;
    setState(() => _sleeping = false);
    await _startCamera();
    _kickIdle();
  }

  Future<void> _stopCamera() async {
    try {
      await _controller.stop();
    } on MobileScannerException {
      // 이미 꺼져 있음
    }
  }

  Future<void> _startCamera() async {
    try {
      await _controller.start();
    } on MobileScannerException {
      // 실패하면 errorBuilder 가 "카메라 다시 켜기" 를 보여 준다
    }
  }

  Future<void> _pause() async {
    _paused = true;
    _idle?.cancel();
    await _stopCamera();
    if (mounted && _torch) setState(() => _torch = false);
  }

  Future<void> _resume() async {
    _paused = false;
    if (_sleeping) return;
    await _startCamera();
    _kickIdle();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _foreground) return;
    setState(() {
      _foreground = fg;
      // 카메라가 멈추면 손전등도 꺼지므로 버튼 상태를 맞춘다
      if (!fg) _torch = false;
      // 앱으로 돌아오면 바로 스캔할 수 있게 절전을 푼다
      if (fg) _sleeping = false;
    });
    if (fg) {
      if (!_paused) unawaited(_startCamera());
      _kickIdle();
    } else {
      _idle?.cancel();
      // 백그라운드에서는 카메라를 확실히 끈다 (iOS 가 멈추더라도 명시적으로)
      unawaited(_stopCamera());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activeViewfinders.remove(this);
    _idle?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _retry() async {
    try {
      await _controller.stop();
      await _controller.start();
    } on MobileScannerException {
      // 실패하면 errorBuilder 가 다시 오류 화면을 보여 준다
    }
    _kickIdle();
  }

  void _onDetect(BarcodeCapture capture) {
    _kickIdle();
    if (widget.failed) return;
    for (final b in capture.barcodes) {
      final v = b.rawValue?.trim();
      if (v != null && v.isNotEmpty) {
        widget.onCode(v);
        return;
      }
    }
  }

  /// 카메라 영역 안의 스캔 프레임 위치. 아래 안내 문구(약 34px)와 도구 버튼(56px) 자리를 빼고 가운데에 둔다.
  Rect _frameRect(Size area, {required bool big}) {
    final w = (big ? 280.0 : 270.0).clamp(0.0, area.width - 32);
    final h = big ? 150.0 : 120.0;
    final below = 34.0 + (widget.showTools ? 56.0 : 0.0);
    final cy = ((area.height - below) / 2).clamp(h / 2 + 8, double.infinity);
    return Rect.fromCenter(center: Offset(area.width / 2, cy), width: w, height: h);
  }

  @override
  Widget build(BuildContext context) {
    final frameColor = widget.failed ? const Color(0xFFF07167) : Colors.white;
    final big = widget.height == null;
    final box = Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      // 높이를 null 로 두면 Container 가 ConstrainedBox 를 빼고 그려서, 높이가 바뀔 때 아래 MobileScanner 가
      // 새로 만들어진다. 그러면 이전 MobileScanner 가 정리되며 같은 카메라를 꺼 버려 검은 화면이 된다.
      // 그래서 항상 높이를 준다 (Expanded 안에서는 무한대 = 남은 공간을 다 씀).
      height: widget.height ?? double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.failed ? AppColors.cameraFail : AppColors.camera,
        borderRadius: BorderRadius.circular(12),
      ),
      // 인식 범위(scanWindow)를 화면의 모서리 프레임과 똑같이 맞추려고 크기를 재서 프레임 위치를 직접 정한다.
      child: LayoutBuilder(
        builder: (context, c) {
          final frame = _frameRect(c.biggest, big: big);
          return Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _controller,
                onDetect: _onDetect,
                // 프레임 안에 들어온 바코드만 읽는다 (iOS 는 이 영역만 분석해서 처리량도 줄어든다)
                scanWindow: frame,
                errorBuilder: (context, error) => _CameraError(error: error, onRetry: _retry),
              ),
              if (widget.failed) Container(color: AppColors.cameraFail.withValues(alpha: 0.82)),
              Positioned.fromRect(
                rect: frame,
                child: Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _CornerPainter(frameColor))),
                    // 가운데 고정 안내선. (움직이는 스캔선은 화면을 초당 최대 120번 다시 그려서 배터리·발열이 커서 뺐다)
                    if (!widget.failed)
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Center(
                            child: Container(
                              height: 2,
                              decoration: const BoxDecoration(
                                color: Color(0xFF6E93FF),
                                boxShadow: [BoxShadow(color: Color(0xFF6E93FF), blurRadius: 10)],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                top: frame.bottom + 14,
                child: Text(
                  widget.hint,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    color: widget.failed ? const Color(0xFFF5C7C3) : const Color(0xFFC9CED6),
                  ),
                ),
              ),
              if (widget.showTools)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 16,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _RoundButton(
                        icon: _torch ? Icons.flashlight_off_outlined : Icons.flashlight_on_outlined,
                        tooltip: _torch ? '손전등 끄기' : '손전등 켜기',
                        onTap: () async {
                          await _controller.toggleTorch();
                          setState(() => _torch = !_torch);
                        },
                      ),
                      if (widget.onManualInput != null) ...[
                        const SizedBox(width: 12),
                        _RoundButton(icon: Icons.keyboard_outlined, label: '직접 입력', onTap: widget.onManualInput!),
                      ],
                    ],
                  ),
                ),
              if (_sleeping)
                Material(
                  color: AppColors.camera,
                  child: InkWell(
                    onTap: _wake,
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.videocam_off_outlined, color: Color(0xFFC9CED6), size: 28),
                          SizedBox(height: 10),
                          Text('배터리를 아끼려고 카메라를 껐어요', style: TextStyle(color: Color(0xFFC9CED6), fontSize: 14)),
                          SizedBox(height: 4),
                          Text(
                            '눌러서 다시 켜기',
                            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              // 백그라운드(앱 전환기 미리보기 포함)에서는 마지막 카메라 화면 대신 검은 화면
              if (!_foreground) const ColoredBox(color: Colors.black),
            ],
          );
        },
      ),
    );
    // 높이를 바꿔도(조회 ↔ 검수) 위젯 구조가 같아야 카메라가 다시 만들어지지 않는다.
    // flex 0 인 Expanded 는 고정 높이 위젯처럼 배치된다.
    return Expanded(flex: big ? 1 : 0, child: box);
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap, this.label, this.tooltip});
  final IconData icon;
  final String? label;
  final String? tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final child = Material(
      color: Colors.white.withValues(alpha: 0.14),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          width: label == null ? 48 : null,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 18),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 20),
                if (label != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    label!,
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? child : Tooltip(message: tooltip!, child: child);
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error, required this.onRetry});
  final MobileScannerException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Container(
      color: AppColors.camera,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            denied ? '카메라 권한이 필요해요.\n설정 앱에서 카메라를 허용해 주세요.' : '카메라를 열 수 없어요.\n블루투스 스캐너나 직접 입력을 써 주세요.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFC9CED6), fontSize: 14, height: 1.5),
          ),
          if (!denied) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('카메라 다시 켜기'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0x66FFFFFF)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  _CornerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const len = 26.0, r = 8.0;
    final p = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final w = size.width, h = size.height;
    void corner(double x, double y, double dx, double dy) {
      final path = Path()
        ..moveTo(x, y + dy * len)
        ..lineTo(x, y + dy * r)
        ..quadraticBezierTo(x, y, x + dx * r, y)
        ..lineTo(x + dx * len, y);
      canvas.drawPath(path, p);
    }

    corner(1.5, 1.5, 1, 1);
    corner(w - 1.5, 1.5, -1, 1);
    corner(1.5, h - 1.5, 1, -1);
    corner(w - 1.5, h - 1.5, -1, -1);
  }

  @override
  bool shouldRepaint(_CornerPainter old) => old.color != color;
}
