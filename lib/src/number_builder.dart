import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'hanzi_text.dart';
import 'numbers_zh.dart';

/// Поле для числа: показує, з яких частин його складають китайською.
class NumberBuilder extends StatefulWidget {
  const NumberBuilder({super.key});

  @override
  State<NumberBuilder> createState() => _NumberBuilderState();
}

class _NumberBuilderState extends State<NumberBuilder> {
  final _input = TextEditingController(text: '2026');

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = int.tryParse(_input.text);
    final parts = n == null ? const <NumberPart>[] : numberPartsZh(n);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Склади своє число', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _input,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter('$maxNumberZh'.length),
              ],
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Число цифрами, до 99 999 999',
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (parts.isNotEmpty) ...[
              const SizedBox(height: 12),
              HanziText(
                parts.map((p) => p.zh).join(),
                parts.map((p) => p.pinyin).join(' '),
                size: 26,
                align: WrapAlignment.start,
              ),
              const SizedBox(height: 8),
              for (final p in parts)
                Text(
                  p.value == 0 && parts.length > 1
                      ? '${p.zh}: порожній розряд'
                      : '${p.zh} = ${spacedNumber(p.value)}',
                  locale: zhLocale,
                  style: theme.textTheme.bodyLarge,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 35000 → 35 000.
String spacedNumber(int n) =>
    '$n'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}\u00A0');
