#!/bin/zsh
set -euo pipefail

project_root="${0:A:h:h}"
build_root="$project_root/build"
fixtures="$project_root/.build/fixtures"
developer_dir="/Applications/Xcode.app/Contents/Developer"

DEVELOPER_DIR="$developer_dir" cmake -S "$project_root" -B "$build_root" -G Xcode
DEVELOPER_DIR="$developer_dir" cmake --build "$build_root" --config Release --target VLCProbe

probe="$build_root/Release/VLCProbe"
DYLD_LIBRARY_PATH="$project_root/Vendor/VLC/lib" "$probe" "$project_root/Vendor/VLC/plugins" "$fixtures"/sample.{mp4,mkv,webm,avi,flv}

codesign --verify --deep --strict "$project_root/dist/BuyukListe.app"
if otool -L "$project_root/dist/BuyukListe.app/Contents/MacOS/BuyukListe" | grep -qE '/Applications/(VLC|mpv)'; then
  print -u2 "Harici VLC/mpv bağımlılığı bulundu."
  exit 1
fi

for extension in BuyukListePreview BuyukListeThumbnail; do
  test -x "$project_root/dist/BuyukListe.app/Contents/PlugIns/$extension.appex/Contents/MacOS/$extension"
done

print "Tüm smoke testleri geçti."
