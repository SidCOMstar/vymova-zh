#!/usr/bin/env bash
# Завантажує модель розпізнавання мовлення. У git її нема: бере CI перед збіркою.
#   assets/asr/ — Zipformer small CTC, китайська, int8, ~26 МБ (k2-fsa).
# Ліцензію саме цієї збірки на сторінці моделі не вказано; споріднена
# pkufool/zipformer-small-streaming — Apache-2.0. З'ясувати до публікації.
set -euo pipefail
cd "$(dirname "$0")/.."
name=sherpa-onnx-streaming-zipformer-small-ctc-zh-int8-2025-04-01
work=build/asr-download
mkdir -p "$work" assets/asr
if [ -f assets/asr/model.int8.onnx ]; then
  echo "Модель уже є"
  exit 0
fi
curl -fsSL -o "$work/zh.tar.bz2" "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/$name.tar.bz2"
# Підмінений чи зіпсований файл зупинить збірку (сума від 2026-12-23).
echo "b3b309f7ce4a737195fcc6963ea19b0653a7d3401580af5ae0d3e284cbb71f0b  $work/zh.tar.bz2" | sha256sum -c -
tar xjf "$work/zh.tar.bz2" -C "$work"
cp "$work/$name/model.int8.onnx" "$work/$name/tokens.txt" assets/asr/
ls -la assets/asr
