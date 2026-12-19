#!/bin/sh
# Restore the two external runtime assets. Only verified downloads are installed.
set -eu
export LC_ALL=C
cd "$(dirname "$0")/.."
mkdir -p Vendor
model_hash=061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a
framework_hash=c805cbbcb8020ea91e9b3cd7b3e1069a6d5549a06a98aad4169a859a786f9460
check_file() {
  printf '%s  %s\n' "$1" "$2" | shasum -a 256 -c -
}
download_asset() {
  curl --fail --location --proto '=https' --proto-redir '=https' --retry 3 --connect-timeout 45 -o "$2" "$1"
}
if [ ! -f Vendor/llama.framework/llama ]; then
  archive=Vendor/llama-b13494-xcframework.zip
  if [ ! -f "$archive" ]; then
    download_asset 'https://github.com/ggml-org/llama.cpp/releases/download/b13494/llama-b13494-xcframework.zip' "$archive.part"
    check_file "$framework_hash" "$archive.part"
    mv "$archive.part" "$archive"
  fi
  check_file "$framework_hash" "$archive"
  tmp="$(mktemp -d)"
  unzip -qo "$archive" 'build-apple/llama.xcframework/ios-arm64/llama.framework/*' -d "$tmp"
  ditto "$tmp/build-apple/llama.xcframework/ios-arm64/llama.framework" Vendor/llama.framework
  test -f Vendor/llama.framework/llama
fi
if [ -f Vendor/Qwen.gguf ]; then
  check_file "$model_hash" Vendor/Qwen.gguf
else
  model_path=Qwen/Qwen3-1.7B-GGUF/resolve/main/Qwen3-1.7B-Q8_0.gguf
  if ! download_asset "https://huggingface.co/$model_path" Vendor/Qwen.gguf.part; then
    download_asset "https://modelscope.cn/models/$model_path" Vendor/Qwen.gguf.part
  fi
  check_file "$model_hash" Vendor/Qwen.gguf.part
  mv Vendor/Qwen.gguf.part Vendor/Qwen.gguf
fi
echo "Open Life.xcodeproj in Xcode."
