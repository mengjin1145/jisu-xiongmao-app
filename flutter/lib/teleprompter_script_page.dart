import 'package:flutter/material.dart';

import 'store.dart';
import 'teleprompter_overlay.dart';

const _ink = Color(0xFF1F2328);
const _ink2 = Color(0xFF5B6470);
const _line = Color(0xFFEEF0F3);
const _paper = Colors.white;
const _primary = Color(0xFF2B2B2B);
const _accent = Color(0xFF3FAE5A);
const _accentSoft = Color(0xFFE7F6EB);

class TeleprompterScriptPage extends StatefulWidget {
  const TeleprompterScriptPage({super.key, required this.store});
  final Store store;

  @override
  State<TeleprompterScriptPage> createState() => _TeleprompterScriptPageState();
}

class _TeleprompterScriptPageState extends State<TeleprompterScriptPage> {
  late final TextEditingController _text;
  double _fontSize = 28;
  double _speed = 40;

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: store.teleprompterScript);
    _fontSize = store.teleprompterFontSize;
    _speed = store.teleprompterSpeed;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _saveDraft() {
    store.teleprompterScript = _text.text.trim();
    store.teleprompterFontSize = _fontSize;
    store.teleprompterSpeed = _speed;
  }

  void _startShoot() {
    final script = _text.text.trim();
    if (script.isEmpty) {
      store.show('请先粘贴或输入台本');
      return;
    }
    _saveDraft();
    store.go('teleprompter_shoot');
  }

  Future<void> _startOverlay() async {
    final script = _text.text.trim();
    if (script.isEmpty) {
      store.show('请先粘贴或输入台本');
      return;
    }
    _saveDraft();
    final err = await startTeleprompterOverlay(
      script: script,
      fontSize: _fontSize,
      speed: _speed,
      smart: store.teleprompterSmart,
    );
    if (err != null) {
      store.show(err);
      return;
    }
    store.show('悬浮提词已开启，可切换到其它 App 拍摄');
  }

  @override
  Widget build(BuildContext context) {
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
                      fontSize: 17, fontWeight: FontWeight.w800, color: _ink)),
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
        const SizedBox(height: 8),
        Text(
            store.teleprompterSmart
                ? '智能模式：边说边听，台本按匹配进度滚动（成片不含字幕）'
                : '匀速模式：按设定速度滚动。可 App 内拍摄或悬浮到其它 App（成片不含字幕）',
            style: const TextStyle(color: _ink2, fontSize: 13, height: 1.4)),
        if (store.teleprompterSmart && store.asrHint.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('识别引擎：${store.asrLabel} · ${store.asrHint}',
              style: const TextStyle(color: _ink2, fontSize: 12, height: 1.35)),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            ChoiceChip(
              label: const Text('匀速'),
              selected: !store.teleprompterSmart,
              onSelected: (_) => setState(() => store.teleprompterSmart = false),
              selectedColor: _accentSoft,
              labelStyle: TextStyle(
                color: !store.teleprompterSmart ? _accent : _ink2,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('智能跟语速'),
              selected: store.teleprompterSmart,
              onSelected: (_) => setState(() => store.teleprompterSmart = true),
              selectedColor: _accentSoft,
              labelStyle: TextStyle(
                color: store.teleprompterSmart ? _accent : _ink2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _text,
          maxLines: 12,
          minLines: 8,
          style: TextStyle(fontSize: _fontSize.clamp(16, 40), height: 1.45),
          decoration: InputDecoration(
            hintText: '在这里粘贴或输入台本…',
            filled: true,
            fillColor: _paper,
            contentPadding: const EdgeInsets.all(14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _accent, width: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _sliderRow(
          label: '字号',
          valueLabel: _fontSize.round().toString(),
          value: _fontSize,
          min: 18,
          max: 48,
          onChanged: (v) => setState(() => _fontSize = v),
        ),
        if (!store.teleprompterSmart) ...[
          const SizedBox(height: 8),
          _sliderRow(
            label: '速度',
            valueLabel: '${_speed.round()} px/s',
            value: _speed,
            min: 16,
            max: 120,
            onChanged: (v) => setState(() => _speed = v),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final e in [('慢', 24.0), ('中', 40.0), ('快', 72.0)])
                ChoiceChip(
                  label: Text(e.$1),
                  selected: (_speed - e.$2).abs() < 0.5,
                  onSelected: (_) => setState(() => _speed = e.$2),
                  selectedColor: _accentSoft,
                  labelStyle: TextStyle(
                    color: (_speed - e.$2).abs() < 0.5 ? _accent : _ink2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _startShoot,
                  style: FilledButton.styleFrom(
                    backgroundColor: _primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('开始拍摄',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _startOverlay,
                  style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('悬浮提词',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _sliderRow({
    required String label,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const Spacer(),
            Text(valueLabel, style: const TextStyle(fontSize: 13, color: _ink2)),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          activeColor: _accent,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
