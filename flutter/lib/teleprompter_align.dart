/// 把台本/识别结果规范成可匹配的字符序列（中文、字母、数字）。
String normalizePromptText(String input) {
  final buf = StringBuffer();
  for (final r in input.runes) {
    final c = String.fromCharCode(r);
    if (RegExp(r'[0-9a-zA-Z\u4e00-\u9fff]').hasMatch(c)) {
      buf.write(c.toLowerCase());
    }
  }
  return buf.toString();
}

/// 根据 ASR 文本在台本中前向匹配，输出 0~1 进度。
class ScriptAligner {
  ScriptAligner(String script) : _norm = normalizePromptText(script);

  final String _norm;
  int cursor = 0;

  bool get isEmpty => _norm.isEmpty;
  int get length => _norm.length;

  /// 喂入识别文本；匹配成功返回进度，否则 null。
  double? feed(String heard) {
    if (_norm.isEmpty) return 0;
    final h = normalizePromptText(heard);
    if (h.isEmpty) return null;

    final maxNeedle = h.length < 16 ? h.length : 16;
    final searchFrom = (cursor - 12).clamp(0, _norm.length);

    for (var len = maxNeedle; len >= 4; len--) {
      if (h.length < len) continue;
      final needle = h.substring(h.length - len);
      final idx = _norm.indexOf(needle, searchFrom);
      if (idx < 0) continue;
      // 只允许前进或小幅回退（改口）
      if (idx + len < cursor - 20) continue;
      cursor = idx + len;
      if (cursor > _norm.length) cursor = _norm.length;
      return cursor / _norm.length;
    }

    // 短词：至少 2 字且紧跟当前进度
    if (h.length >= 2) {
      final needle = h.length <= 4 ? h : h.substring(h.length - 4);
      final idx = _norm.indexOf(needle, cursor);
      if (idx >= 0 && idx <= cursor + 24) {
        cursor = idx + needle.length;
        if (cursor > _norm.length) cursor = _norm.length;
        return cursor / _norm.length;
      }
    }
    return null;
  }

  void reset() => cursor = 0;
}
