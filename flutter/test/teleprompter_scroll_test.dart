import 'package:flutter_test/flutter_test.dart';
import 'package:jisuxiongmao/teleprompter_scroll.dart';

void main() {
  test('tick advances offset by speed * dt and stops at max', () {
    final s = TeleprompterScroller(pixelsPerSecond: 100);
    s.setMaxOffset(50);
    s.start();
    expect(s.tick(0.2), 20);
    expect(s.tick(0.5), 50);
    expect(s.running, isFalse);
    expect(s.tick(1), 50);
  });

  test('pause freezes offset', () {
    final s = TeleprompterScroller(pixelsPerSecond: 40);
    s.setMaxOffset(1000);
    s.start();
    s.tick(1);
    s.pause();
    expect(s.tick(10), 40);
  });

  test('start after finished restarts from top', () {
    final s = TeleprompterScroller(pixelsPerSecond: 100);
    s.setMaxOffset(10);
    s.start();
    s.tick(1);
    expect(s.offset, 10);
    s.start();
    expect(s.offset, 0);
    expect(s.running, isTrue);
  });
}
