import 'dart:async';

import 'package:speech_to_text/speech_to_text.dart';

/// 端上连续听写（系统 ASR），供智能跟读使用。
class TeleprompterListener {
  final SpeechToText _speech = SpeechToText();
  bool _ready = false;
  bool _wantListen = false;
  void Function(String text)? onText;
  void Function(String message)? onError;

  bool get isListening => _speech.isListening;

  Future<bool> ensureReady() async {
    if (_ready) return true;
    _ready = await _speech.initialize(
      onError: (e) => onError?.call(e.errorMsg),
      onStatus: (status) {
        if (_wantListen &&
            (status == 'done' || status == 'notListening') &&
            !_speech.isListening) {
          // 系统听写常在停顿后结束，自动续听
          Future<void>.delayed(const Duration(milliseconds: 350), () {
            if (_wantListen && !_speech.isListening) {
              unawaited(_listenOnce());
            }
          });
        }
      },
    );
    return _ready;
  }

  Future<bool> start() async {
    _wantListen = true;
    final ok = await ensureReady();
    if (!ok) {
      onError?.call('无法启动语音识别，请检查麦克风与系统语音服务');
      return false;
    }
    return _listenOnce();
  }

  Future<bool> _listenOnce() async {
    if (!_wantListen || !_ready) return false;
    try {
      await _speech.listen(
        onResult: (result) {
          final t = result.recognizedWords.trim();
          if (t.isNotEmpty) onText?.call(t);
        },
        listenOptions: SpeechListenOptions(
          listenFor: const Duration(minutes: 60),
          pauseFor: const Duration(seconds: 4),
          partialResults: true,
          localeId: 'zh_CN',
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
      );
      return true;
    } catch (e) {
      onError?.call('听写启动失败');
      return false;
    }
  }

  Future<void> stop() async {
    _wantListen = false;
    try {
      await _speech.stop();
    } catch (_) {}
  }

  Future<void> cancel() async {
    _wantListen = false;
    try {
      await _speech.cancel();
    } catch (_) {}
  }
}
