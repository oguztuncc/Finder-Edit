#!/bin/zsh
set -euo pipefail

project_root="${0:A:h:h}"
build_root="$project_root/build"
developer_dir="/Applications/Xcode.app/Contents/Developer"

if [[ ! -d "$project_root/Vendor/VLC" ]]; then
  "$project_root/scripts/fetch-vlc.sh"
fi

DEVELOPER_DIR="$developer_dir" cmake -S "$project_root" -B "$build_root" -G Xcode
DEVELOPER_DIR="$developer_dir" cmake --build "$build_root" --config Release --target BuyukListe

app_path="$build_root/Release/BuyukListe.app"
if [[ ! -d "$app_path" ]]; then
  print -u2 "Derlenen uygulama bulunamadı: $app_path"
  exit 1
fi

mkdir -p "$project_root/dist"
rm -rf "$project_root/dist/BuyukListe.app"
ditto "$app_path" "$project_root/dist/BuyukListe.app"

find "$project_root/dist/BuyukListe.app/Contents" -type f \( -name '*.dylib' -o -perm +111 \) -print0 | while IFS= read -r -d '' binary; do
  codesign --force --sign - "$binary" 2>/dev/null || true
done
find "$project_root/dist/BuyukListe.app/Contents/PlugIns" -name '*.appex' -maxdepth 1 -print0 | while IFS= read -r -d '' extension; do
  codesign --force --deep --sign - --entitlements "$project_root/Resources/Extension.entitlements" "$extension"
done
codesign --force --sign - "$project_root/dist/BuyukListe.app"
codesign --verify --deep --strict --verbose=2 "$project_root/dist/BuyukListe.app"
print "Hazır: $project_root/dist/BuyukListe.app"
