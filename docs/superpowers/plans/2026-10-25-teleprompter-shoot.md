# 提词拍摄 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在工具页增加「提词拍摄」：台本编辑 → 前置预览叠匀速提词 → App 内录像保存相册。

**Architecture:** `camera` 负责预览与录像；台本用独立 `TeleprompterScroller` 按像素/秒驱动 `ScrollController`；叠字仅在 UI 层，不进入成片。路由走 `teleprompter` / `teleprompter_shoot`，不复用 `ToolWorkPage`。

**Tech Stack:** Flutter、`camera`、`permission_handler`、`path_provider`、`image_gallery_saver`

---

## File map

| File | Role |
|------|------|
| `flutter/lib/teleprompter_scroll.dart` | 匀速滚动纯逻辑 |
| `flutter/test/teleprompter_scroll_test.dart` | 滚动单测 |
| `flutter/lib/teleprompter_script_page.dart` | 台本页 |
| `flutter/lib/teleprompter_shoot_page.dart` | 拍摄页 |
| `flutter/lib/store.dart` | 台本参数 + `openTool` 分流 |
| `flutter/lib/ui.dart` | 工具入口 + 路由 |
| `flutter/pubspec.yaml` | 加 `camera` |
| `flutter/android/.../AndroidManifest.xml` | CAMERA / RECORD_AUDIO |

### Task 1: TeleprompterScroller + 测试

**Files:**
- Create: `flutter/lib/teleprompter_scroll.dart`
- Create: `flutter/test/teleprompter_scroll_test.dart`

- [x] **Step 1: 写失败测试**

```dart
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
}
```

- [ ] **Step 2: 实现 `TeleprompterScroller`**（`start`/`pause`/`reset`/`setMaxOffset`/`tick`/`pixelsPerSecond`）
- [ ] **Step 3: `flutter test test/teleprompter_scroll_test.dart` 通过**
- [ ] **Step 4: Commit** `feat: add teleprompter scroller`

### Task 2: 依赖与权限

- [ ] **Step 1:** `pubspec.yaml` 增加 `camera: ^0.11.0+2`（或 pub 解析兼容版本），`flutter pub get`
- [ ] **Step 2:** Manifest 增加 `CAMERA`、`RECORD_AUDIO`；可选 `uses-feature camera`
- [ ] **Step 3: Commit** `chore: add camera deps and permissions`

### Task 3: Store 与路由接入

**Files:** Modify `store.dart`, `ui.dart`

- [ ] Store 字段：`teleprompterScript`、`teleprompterFontSize`（默认 28）、`teleprompterSpeed`（默认 40 px/s）
- [ ] `openTool`：`id == 'teleprompter'` → `go('teleprompter')`，否则仍 `go('tool')`
- [ ] `_toolItems` 增加提词拍摄项
- [ ] `App` switch：`teleprompter` → ScriptPage，`teleprompter_shoot` → ShootPage
- [ ] 底栏：`tool` 高亮逻辑若含 `teleprompter*` 一并高亮 tools（与现有 `tool` 一致）
- [ ] Commit `feat: wire teleprompter tool entry`

### Task 4: 台本页

**Files:** Create `teleprompter_script_page.dart`

- [ ] 文本框 + 字号/速度调节 +「开始拍摄」
- [ ] 空台本 Toast；否则写入 store 并 `go('teleprompter_shoot')`
- [ ] UI 风格贴近现有工具页（`paper`/`accent`/`CenterBar`）
- [ ] Commit `feat: add teleprompter script page`

### Task 5: 拍摄页

**Files:** Create `teleprompter_shoot_page.dart`

- [ ] 申请 `Permission.camera` + `Permission.microphone`
- [ ] 初始化前置 `CameraController`（audio: true），`CameraPreview` 全屏
- [ ] 叠层：`ListView`/`SingleChildScrollView` + `TeleprompterScroller` 用 `Ticker` 驱动
- [ ] 顶栏：关闭（`store.back`）、切换摄像头、字号±、速度±、暂停滚动
- [ ] 底栏：3 秒倒计时 → `startVideoRecording`；停止 → `stopVideoRecording` → `ImageGallerySaver.saveFile` → Toast
- [ ] dispose 释放 camera / ticker
- [ ] Commit `feat: add teleprompter shoot page`

### Task 6: 验收

- [ ] `flutter test`
- [ ] `flutter analyze` 相关文件无 error
- [ ] 真机/模拟器：工具入口 → 录一小段 → 相册有无字幕成片

---

## Spec coverage

| Spec | Task |
|------|------|
| 工具入口、无新 Tab | 3 |
| 免费 | 无需鉴权 |
| 叠字预览 | 5 |
| 匀速可调/暂停 | 1,4,5 |
| 录像进相册无字幕 | 5 |
| 权限 | 2,5 |
| 不碰后端 | — |
