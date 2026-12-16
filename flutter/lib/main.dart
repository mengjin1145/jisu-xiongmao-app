import 'package:flutter/material.dart';

import 'store.dart';
import 'teleprompter_overlay.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JisoxmaoApp());
}

/// 系统悬浮窗独立入口（flutter_overlay_window）。
@pragma('vm:entry-point')
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TeleprompterOverlayApp());
}

class JisoxmaoApp extends StatefulWidget {
  const JisoxmaoApp({super.key});

  @override
  State<JisoxmaoApp> createState() => _JisoxmaoAppState();
}

class _JisoxmaoAppState extends State<JisoxmaoApp> with WidgetsBindingObserver {
  final store = Store();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      store.onResume();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '极速喵',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(seedColor: accent, primary: primary),
      ),
      // 安卓「显示大小 / 字体大小」会把逻辑字号整体放大，设计稿无此缩放，
      // 首页卡片就会显得又高又挤。限制缩放后各机表现更接近设计稿。
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final clamped = mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.0);
        return MediaQuery(
          data: mq.copyWith(textScaler: clamped),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: ListenableBuilder(
        listenable: store,
        builder: (context, _) => AppShell(store: store),
      ),
    );
  }
}
