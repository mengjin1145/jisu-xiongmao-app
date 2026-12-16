/// 匀速提词滚动：按像素/秒推进 offset，到达 max 后自动停。
class TeleprompterScroller {
  TeleprompterScroller({this.pixelsPerSecond = 40});

  double pixelsPerSecond;
  double offset = 0;
  double maxOffset = 0;
  bool running = false;

  void setMaxOffset(double max) {
    maxOffset = max < 0 ? 0 : max;
    if (offset > maxOffset) offset = maxOffset;
  }

  void start() {
    if (maxOffset <= 0) return;
    if (offset >= maxOffset) offset = 0;
    running = true;
  }

  void pause() => running = false;

  void reset() {
    offset = 0;
    running = false;
  }

  /// 推进 [dtSeconds] 秒，返回新的 offset。
  double tick(double dtSeconds) {
    if (!running || maxOffset <= 0 || dtSeconds <= 0) return offset;
    offset = (offset + pixelsPerSecond * dtSeconds).clamp(0.0, maxOffset);
    if (offset >= maxOffset) running = false;
    return offset;
  }

  /// 按台本进度 0~1 跳转（智能跟读）。
  double seekToRatio(double ratio) {
    if (maxOffset <= 0) {
      offset = 0;
      return offset;
    }
    offset = (maxOffset * ratio.clamp(0.0, 1.0)).clamp(0.0, maxOffset);
    if (offset >= maxOffset) running = false;
    return offset;
  }
}
