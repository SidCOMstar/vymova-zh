// Ознаки тонів для навчання: dart run tools/tones/extract.dart <список> <вихід>
// Рядок списку: шлях до .f32 (моно, 16 кГц, float32), таб, будь-які мітки.
import 'dart:io';
import 'dart:typed_data';

import 'package:vymova_zh/src/tone.dart';

void main(List<String> a) {
  final out = File(a[1]).openWrite();
  for (final line in File(a[0]).readAsLinesSync()) {
    final path = line.split('\t').first;
    final bytes = File(path).readAsBytesSync();
    final x = Float32List.sublistView(bytes);
    final c = toneContour(trackPitch(x, 16000));
    if (c == null) continue;
    out.writeln(
      '$line\t${c.mean.toStringAsFixed(3)}\t${c.features.map((v) => v.toStringAsFixed(4)).join(' ')}',
    );
  }
  out.close();
}
