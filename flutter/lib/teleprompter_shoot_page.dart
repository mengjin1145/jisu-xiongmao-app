import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'store.dart';
import 'teleprompter_align.dart';
import 'teleprompter_listen.dart';
import 'teleprompter_scroll.dart';

const _ink2 = Color(0xFF5B6470);
const _primary = Color(0xFF2B2B2B);

class TeleprompterShootPage extends StatefulWidget {
  const TeleprompterShootPage({super.key, required this.store});
  final Store store;

  @override
  State<TeleprompterShootPage> createState() => _TeleprompterShootPageState();
}

class _TeleprompterShootPageState extends State<TeleprompterShootPage>
    with SingleTickerProviderStateMixin {
  Store get store => widget.store;

  CameraController? _camera;
  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;
  String? _error;

  late final TeleprompterScroller _scroller;
  late final ScrollController _scroll;
  Ticker? _ticker;
  Duration _lastTick = Duration.zero;

  double _fontSize = 28;
  bool _recording = false;
  bool _busy = false;
  int _countdown = 0;
  Duration _recordElapsed = Duration.zero;
  Timer? _recordTimer;
  Timer? _countdownTimer;

  late final bool _smart;
  late final ScriptAligner _aligner;
  TeleprompterListener? _listener;
  String _heardHint = '';

  @override
  void initState() {
    super.initState();
    _fontSize = store.teleprompterFontSize;
    _smart = store.teleprompterSmart;
    _aligner = ScriptAligner(store.teleprompterScript);
    _scroller = TeleprompterScroller(pixelsPerSecond: store.teleprompterSpeed);
    _scroll = ScrollController();
    _initCamera();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _recordTimer?.cancel();
    unawaited(_listener?.cancel() ?? Future.value());
    _ticker?.dispose();
    _scroll.dispose();
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    final cam = await Permission.camera.request();
    final mic = await Permission.microphone.request();
    if (!cam.isGranted || !mic.isGranted) {
      setState(() => _error = '需要相机和麦克风权限才能拍摄，请在系统设置中开启');
      return;
    }
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        setState(() => _error = '未检测到摄像头');
        return;
      }
      final front = _cameras.indexWhere(
          (c) => c.lensDirection == CameraLensDirection.front);
      _cameraIndex = front >= 0 ? front : 0;
      await _openCamera(_cameraIndex);
      _startTicker();
      if (_smart) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _syncMaxOffset();
          unawaited(_startSmartListen());
        });
      }
    } catch (e) {
      setState(() => _error = '相机启动失败：$e');
    }
  }

  Future<void> _startSmartListen() async {
    _listener ??= TeleprompterListener();
    _listener!.onText = _onHeard;
    _listener!.onError = (m) {
      if (mounted) setState(() => _heardHint = m);
    };
    final ok = await _listener!.start();
    if (!mounted) return;
    setState(() => _heardHint = ok ? '聆听中…' : '语音识别未启动');
  }

  void _onHeard(String text) {
    if (!_smart) return;
    final ratio = _aligner.feed(text);
    if (ratio == null) return;
    _syncMaxOffset();
    _scroller.seekToRatio(ratio);
    if (_scroll.hasClients) {
      _scroll.jumpTo(_scroller.offset.clamp(
        _scroll.position.minScrollExtent,
        _scroll.position.maxScrollExtent,
      ));
    }
    if (mounted) {
      setState(() => _heardHint =
          text.length > 18 ? '…${text.substring(text.length - 18)}' : text);
    }
  }

  Future<void> _openCamera(int index) async {
    final next = CameraController(
      _cameras[index],
      ResolutionPreset.high,
      enableAudio: true,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    try {
      await next.initialize();
    } catch (e) {
      await next.dispose();
      rethrow;
    }
    final old = _camera;
    if (!mounted) {
      await next.dispose();
      return;
    }
    setState(() {
      _camera = next;
      _cameraIndex = index;
      _error = null;
    });
    await old?.dispose();
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _recording || _busy) return;
    final next = (_cameraIndex + 1) % _cameras.length;
    setState(() => _busy = true);
    try {
      await _openCamera(next);
    } catch (e) {
      store.show('切换摄像头失败');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startTicker() {
    _ticker?.dispose();
    _lastTick = Duration.zero;
    _ticker = createTicker((elapsed) {
      if (_smart) return;
      final dt = _lastTick == Duration.zero
          ? 0.0
          : (elapsed - _lastTick).inMicroseconds / 1e6;
      _lastTick = elapsed;
      if (dt <= 0) return;
      final before = _scroller.offset;
      _scroller.tick(dt);
      if (_scroller.offset != before && _scroll.hasClients) {
        _scroll.jumpTo(_scroller.offset.clamp(
          _scroll.position.minScrollExtent,
          _scroll.position.maxScrollExtent,
        ));
      }
      if (mounted && _scroller.running) setState(() {});
    });
    _ticker!.start();
  }

  void _syncMaxOffset() {
    if (!_scroll.hasClients) return;
    _scroller.setMaxOffset(_scroll.position.maxScrollExtent);
  }

  void _toggleScroll() {
    _syncMaxOffset();
    if (_smart) {
      if (_listener?.isListening == true) {
        unawaited(_listener?.stop());
        setState(() => _heardHint = '已暂停听写');
      } else {
        unawaited(_startSmartListen());
      }
      return;
    }
    setState(() {
      if (_scroller.running) {
        _scroller.pause();
      } else {
        _scroller.pixelsPerSecond = store.teleprompterSpeed;
        _scroller.start();
      }
    });
  }

  void _nudgeSpeed(double delta) {
    if (_smart) return;
    final v = (store.teleprompterSpeed + delta).clamp(16.0, 120.0);
    store.teleprompterSpeed = v;
    _scroller.pixelsPerSecond = v;
    setState(() {});
  }

  void _nudgeFont(double delta) {
    setState(() {
      _fontSize = (_fontSize + delta).clamp(18.0, 48.0);
      store.teleprompterFontSize = _fontSize;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncMaxOffset());
  }

  Future<void> _onRecordPressed() async {
    if (_busy || _countdown > 0) return;
    if (_recording) {
      await _stopRecord();
      return;
    }
    setState(() => _countdown = 3);
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdown <= 1) {
        t.cancel();
        setState(() => _countdown = 0);
        await _startRecord();
      } else {
        setState(() => _countdown -= 1);
      }
    });
  }

  Future<void> _startRecord() async {
    final cam = _camera;
    if (cam == null || !cam.value.isInitialized || cam.value.isRecordingVideo) {
      return;
    }
    setState(() => _busy = true);
    try {
      await cam.startVideoRecording();
      _syncMaxOffset();
      if (_smart) {
        // 录像占麦时听写可能中断，尽量续听
        unawaited(_startSmartListen());
      } else if (!_scroller.running) {
        _scroller.pixelsPerSecond = store.teleprompterSpeed;
        _scroller.start();
      }
      _recordElapsed = Duration.zero;
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _recordElapsed += const Duration(seconds: 1));
      });
      setState(() => _recording = true);
    } catch (e) {
      store.show('无法开始录制');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopRecord() async {
    final cam = _camera;
    if (cam == null || !cam.value.isRecordingVideo) return;
    setState(() => _busy = true);
    _recordTimer?.cancel();
    _scroller.pause();
    try {
      final file = await cam.stopVideoRecording();
      setState(() => _recording = false);
      await _saveToGallery(file.path);
    } catch (e) {
      setState(() => _recording = false);
      store.show('停止录制失败');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveToGallery(String path) async {
    try {
      final dir = await getTemporaryDirectory();
      final name = 'jsx_tp_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final out = '${dir.path}/$name';
      await File(path).copy(out);
      final result = await ImageGallerySaver.saveFile(out, name: name);
      final ok = result is Map &&
          (result['isSuccess'] == true ||
              result['isSuccess'] == 1 ||
              result['filePath'] != null);
      if (!ok) throw Exception('save failed');
      store.show('已保存到相册');
    } catch (_) {
      store.show('保存到相册失败，请检查相册权限');
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          SizedBox(
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Text('提词拍摄',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1F2328))),
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: store.back,
                    icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
          Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _ink2, height: 1.4)),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () {
              setState(() => _error = null);
              _initCamera();
            },
            style: FilledButton.styleFrom(backgroundColor: _primary),
            child: const Text('重试'),
          ),
          TextButton(onPressed: store.back, child: const Text('返回')),
        ],
      );
    }

    final cam = _camera;
    final ready = cam != null && cam.value.isInitialized;

    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ready)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: cam.value.previewSize?.height ?? 720,
                height: cam.value.previewSize?.width ?? 1280,
                child: CameraPreview(cam),
              ),
            )
          else
            const Center(child: CircularProgressIndicator(color: Colors.white)),
          _scriptOverlay(),
          _topBar(),
          _bottomBar(),
          if (_countdown > 0)
            Center(
              child: Text(
                '$_countdown',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 96,
                  fontWeight: FontWeight.w800,
                  shadows: [Shadow(blurRadius: 12, color: Colors.black54)],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _scriptOverlay() {
    final script = store.teleprompterScript;
    return IgnorePointer(
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.fromLTRB(24, 88, 24, 140),
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _syncMaxOffset());
            return false;
          },
          child: SizeChangedLayoutNotifier(
            child: ShaderMask(
              shaderCallback: (rect) {
                return const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.white,
                    Colors.white,
                    Colors.transparent,
                  ],
                  stops: [0, 0.12, 0.88, 1],
                ).createShader(rect);
              },
              blendMode: BlendMode.dstIn,
              child: ListView(
                controller: _scroll,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 160),
                  Text(
                    script,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.92),
                      fontSize: _fontSize,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                      shadows: const [
                        Shadow(blurRadius: 8, color: Colors.black87),
                      ],
                    ),
                  ),
                  const SizedBox(height: 280),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Row(
            children: [
              _roundIcon(Icons.close, () {
                unawaited(_listener?.cancel() ?? Future.value());
                store.back();
              }),
              if (_smart)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(_smart ? '智能' : '',
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                ),
              const Spacer(),
              _chip('字-', () => _nudgeFont(-2)),
              _chip('字+', () => _nudgeFont(2)),
              if (!_smart) ...[
                _chip('慢', () => _nudgeSpeed(-8)),
                _chip('快', () => _nudgeSpeed(8)),
              ],
              _roundIcon(
                _smart
                    ? (_listener?.isListening == true
                        ? Icons.mic
                        : Icons.mic_off)
                    : (_scroller.running ? Icons.pause : Icons.play_arrow),
                _toggleScroll,
              ),
              _roundIcon(Icons.cameraswitch, _switchCamera),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_smart && _heardHint.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    _heardHint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.75), fontSize: 12),
                  ),
                ),
              if (_recording)
                Text(_fmt(_recordElapsed),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _busy ? null : _onRecordPressed,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                  ),
                  alignment: Alignment.center,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: _recording ? 28 : 56,
                    height: _recording ? 28 : 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE53935),
                      borderRadius:
                          BorderRadius.circular(_recording ? 6 : 28),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _recording
                    ? '点击停止并保存'
                    : (_smart ? '点击录制（智能跟读中）' : '点击录制（自动开滚）'),
                style: TextStyle(
                    color: Colors.white.withOpacity(0.8), fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundIcon(IconData icon, VoidCallback onTap) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, color: Colors.white),
      style: IconButton.styleFrom(backgroundColor: Colors.black45),
    );
  }

  Widget _chip(String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}
