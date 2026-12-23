#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p android/app/src/main/assets
cd android/app/src/main/assets
fetch() {
  if echo "$2  $1" | sha256sum -c --status; then return; fi
  curl -fLSs --retry 3 "https://huggingface.co/$3" -o "$1.part"
  echo "$2  $1.part" | sha256sum -c -
  mv "$1.part" "$1"
}
fetch qwen3-0.6b-q4_k_m.gguf ac2d97712095a558e31573f62f466a3f9d93990898b0ec79d7c974c1780d524a \
  unsloth/Qwen3-0.6B-GGUF/resolve/50968a4468ef4233ed78cd7c3de230dd1d61a56b/Qwen3-0.6B-Q4_K_M.gguf
fetch Qwen3-LICENSE.txt 5de36594c10839788a8c589443a8ef9d8b8d17c65a1b5807206ae037fc36c6bd \
  Qwen/Qwen3-0.6B-GGUF/resolve/23749fefcc72300e3a2ad315e1317431b06b590a/LICENSE
