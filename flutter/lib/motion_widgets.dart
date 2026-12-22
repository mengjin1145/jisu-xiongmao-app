import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _accent = Color(0xFF3FAE5A);
const _ink2 = Color(0xFF5B6470);
const _paper = Colors.white;

/// 形变提交：按下缩放 → 收成加载环 → 成功对勾（同按钮内完成）
class MorphCta extends StatefulWidget {
  const MorphCta({
    super.key,
    required this.text,
    required this.onTap,
    this.busy = false,
    this.success = false,
    this.color = _accent,
  });

  final String text;
  final VoidCallback onTap;
  final bool busy;
  final bool success;
  final Color color;

  @override
  State<MorphCta> createState() => _MorphCtaState();
}

class _MorphCtaState extends State<MorphCta> with SingleTickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _spin;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.busy) _spin.repeat();
  }

  @override
  void didUpdateWidget(covariant MorphCta oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.busy && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!widget.busy && _spin.isAnimating) {
      _spin.stop();
      _spin.reset();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loading = widget.busy && !widget.success;
    final success = widget.success;
    final compact = loading || success;

    return LayoutBuilder(
      builder: (context, constraints) {
        final fullW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return AnimatedScale(
          scale: _pressed && !compact ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOutCubic,
              height: 54,
              width: compact ? 54 : fullW,
              decoration: BoxDecoration(
                color: success ? const Color(0xFF2F9E55) : widget.color,
                borderRadius: BorderRadius.circular(compact ? 27 : 16),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(compact ? 27 : 16),
                  onTap: compact ? null : widget.onTap,
                  onHighlightChanged: (v) {
                    if (compact) return;
                    setState(() => _pressed = v);
                    if (v) HapticFeedback.selectionClick();
                  },
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: loading
                          ? RotationTransition(
                              key: const ValueKey('spin'),
                              turns: _spin,
                              child: const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              ),
                            )
                          : success
                              ? const Icon(Icons.check_rounded,
                                  key: ValueKey('ok'),
                                  color: Colors.white,
                                  size: 26)
                              : Text(
                                  widget.text,
                                  key: ValueKey(widget.text),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 长按确认：按住约 1.5 秒执行，松手进度退回
class LongPressConfirm extends StatefulWidget {
  const LongPressConfirm({
    super.key,
    required this.child,
    required this.onConfirm,
    this.duration = const Duration(milliseconds: 1500),
    this.enabled = true,
  });

  final Widget child;
  final Future<void> Function() onConfirm;
  final Duration duration;
  final bool enabled;

  @override
  State<LongPressConfirm> createState() => _LongPressConfirmState();
}

class _LongPressConfirmState extends State<LongPressConfirm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) async {
        if (status != AnimationStatus.completed || _running) return;
        _running = true;
        HapticFeedback.mediumImpact();
        try {
          await widget.onConfirm();
        } finally {
          if (mounted) {
            _ctrl.value = 0;
            _running = false;
          }
        }
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _cancel() {
    if (_running) return;
    if (_ctrl.value > 0 && _ctrl.value < 1) {
      _ctrl.animateBack(0, duration: const Duration(milliseconds: 220));
    } else {
      _ctrl.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.enabled
          ? (_) {
              HapticFeedback.selectionClick();
              _ctrl.forward(from: 0);
            }
          : null,
      onTapUp: widget.enabled ? (_) => _cancel() : null,
      onTapCancel: widget.enabled ? _cancel : null,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              child!,
              if (_ctrl.value > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: Color.lerp(
                              const Color(0x1FE85D5D),
                              const Color(0x4DE85D5D),
                              _ctrl.value,
                            ),
                      ),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: LinearProgressIndicator(
                          value: _ctrl.value,
                          minHeight: 3,
                          backgroundColor: Colors.transparent,
                          color: const Color(0xFFE85D5D),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// 果冻开关：圆点先拉伸再回弹
class JellySwitch extends StatefulWidget {
  const JellySwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<JellySwitch> createState() => _JellySwitchState();
}

class _JellySwitchState extends State<JellySwitch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late Animation<double> _stretch;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _stretch = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.35, end: 0.92), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 0.92, end: 1.0), weight: 30),
    ]).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
  }

  @override
  void didUpdateWidget(covariant JellySwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const w = 48.0;
    const h = 28.0;
    const knob = 22.0;
    final on = widget.value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onChanged(!widget.value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: w,
        height: h,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: on ? _accent : const Color(0xFFD1D5DB),
          borderRadius: BorderRadius.circular(999),
        ),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final stretchX = _stretch.value;
            final stretchY = math.max(0.75, 2 - stretchX);
            return Align(
              alignment: Alignment.lerp(
                    Alignment.centerLeft,
                    Alignment.centerRight,
                    on ? 1.0 : 0.0,
                  ) ??
                  Alignment.centerLeft,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(stretchX, stretchY, 1),
                child: Container(
                  width: knob,
                  height: knob,
                  decoration: BoxDecoration(
                    color: _paper,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.12),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 设置里的点击确认（弹窗二次确认）
class TapConfirmSettingsAction extends StatelessWidget {
  const TapConfirmSettingsAction({
    super.key,
    required this.label,
    required this.message,
    required this.onConfirm,
    this.confirmText = '确认',
    this.danger = false,
  });

  final String label;
  final String message;
  final String confirmText;
  final Future<void> Function() onConfirm;
  final bool danger;

  Future<void> _ask(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          titlePadding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          title: Text(label,
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          content: Text(message,
              style: const TextStyle(fontSize: 13, color: _ink2, height: 1.55)),
          actions: [
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF2F3F5),
                      foregroundColor: const Color(0xFF1F2328),
                      minimumSize: const Size(0, 44),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('取消',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          danger ? const Color(0xFFDC2626) : _accent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(confirmText,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (ok == true) await onConfirm();
  }

  @override
  Widget build(BuildContext context) {
    final color = danger ? const Color(0xFFDC2626) : _ink2;
    return InkWell(
      onTap: () => _ask(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: color.withOpacity(0.55)),
          ],
        ),
      ),
    );
  }
}

/// 设置里的长按危险操作
class LongPressSettingsAction extends StatelessWidget {
  const LongPressSettingsAction({
    super.key,
    required this.label,
    required this.hint,
    required this.onConfirm,
    this.danger = false,
  });

  final String label;
  final String hint;
  final Future<void> Function() onConfirm;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? const Color(0xFFDC2626) : _ink2;
    return LongPressConfirm(
      onConfirm: onConfirm,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hint,
                    style: const TextStyle(fontSize: 12, color: _ink2),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.touch_app_outlined,
              size: 18,
              color: color.withOpacity(0.7),
            ),
          ],
        ),
      ),
    );
  }
}
