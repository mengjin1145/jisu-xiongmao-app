import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'store.dart';
import 'ui.dart';

/// App 内中转页：不依赖远程 HTML，点按钮唤起微信小程序。
class MpJumpPage extends StatefulWidget {
  const MpJumpPage({super.key, required this.store});
  final Store store;

  @override
  State<MpJumpPage> createState() => _MpJumpPageState();
}

class _MpJumpPageState extends State<MpJumpPage> {
  Store get store => widget.store;
  var _opening = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _openWeChat(auto: true);
      });
    });
  }

  Future<void> _openWeChat({bool auto = false}) async {
    final raw = store.mpJumpWxUrl.trim();
    if (raw.isEmpty) {
      if (!auto) store.show('链接无效');
      return;
    }
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final uri = Uri.tryParse(raw);
      if (uri == null) {
        store.show('链接无效');
        return;
      }
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && !auto) {
        store.show('无法打开微信，请确认已安装微信');
      }
    } catch (_) {
      if (!auto) store.show('无法打开微信，请确认已安装微信');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = store.mpJumpTitle.trim().isEmpty
        ? '打开小程序'
        : store.mpJumpTitle.trim();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          decoration: const BoxDecoration(
            color: Color(0xFFFAFBFC),
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: Row(
            children: [
              IconBtn(icon: Icons.chevron_left, onTap: store.back),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ),
              const SizedBox(width: 38),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '正在打开微信小程序',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed:
                          _opening ? null : () => _openWeChat(auto: false),
                      child: Text(
                        _opening ? '正在打开…' : '打开小程序',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
