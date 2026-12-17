#!/bin/bash
set -eu
target="${1:?Pass the exported Xcode source folder containing dummy.swift}"
test -f "$target/dummy.swift" && test -f "$target/dummy.cpp" || exit 1
cp "$(dirname "$0")/PhotoPicker.swift" "$target/dummy.swift"
if ! grep -q start_background_picker "$target/dummy.cpp"; then
cat >> "$target/dummy.cpp" <<'CPP'

extern "C" void start_background_picker();
__attribute__((constructor)) static void setup_background_picker() {
    start_background_picker();
}
CPP
fi
# The native launch screen precedes Godot's own splash setting.
splash="$target/Images.xcassets/SplashImage.imageset"
for scale in 2 3; do
    cp "$(dirname "$0")/../../art/boot/blank.png" "$splash/splash@${scale}x.png"
done
plist="$target/GenshinInst-Info.plist"
plutil -replace NSPhotoLibraryUsageDescription -string '选择一张照片作为乐器演奏背景。' "$plist"
for key in NSCameraUsageDescription NSMicrophoneUsageDescription; do
    if [[ "$(plutil -extract "$key" raw "$plist" 2>/dev/null || true)" == "" ]]; then
        plutil -remove "$key" "$plist" || true
    fi
done
