#!/bin/zsh
set -euo pipefail

project_root="${0:A:h:h}"
vendor_root="$project_root/Vendor/VLC"
cache_root="$project_root/.build/vlc-cache"
version="3.0.23"
archive_name="vlc-${version}-arm64.dmg"
download_url="https://get.videolan.org/vlc/${version}/macosx/${archive_name}"

mkdir -p "$cache_root" "$vendor_root"
archive_path="$cache_root/$archive_name"

if [[ ! -f "$archive_path" ]]; then
  curl --fail --location --progress-bar "$download_url" --output "$archive_path"
fi

expected_sha_file="$project_root/Resources/vlc-${version}-arm64.sha256"
if [[ ! -f "$expected_sha_file" ]]; then
  print -u2 "Checksum dosyası eksik: $expected_sha_file"
  exit 1
fi
expected_sha="$(awk '{print $1}' "$expected_sha_file")"
actual_sha="$(shasum -a 256 "$archive_path" | awk '{print $1}')"
if [[ "$actual_sha" != "$expected_sha" ]]; then
  print -u2 "VLC checksum doğrulaması başarısız. Beklenen: $expected_sha, bulunan: $actual_sha"
  exit 1
fi

mount_point="$(mktemp -d /tmp/buyukliste-vlc.XXXXXX)"
temporary_base="$(mktemp /tmp/buyukliste-vlc-image.XXXXXX)"
rm -f "$temporary_base"
converted_image="$temporary_base.cdr"
cleanup() {
  hdiutil detach "$mount_point" -quiet 2>/dev/null || true
  rm -f "$converted_image"
  rmdir "$mount_point" 2>/dev/null || true
}
trap cleanup EXIT

# Converting first avoids a macOS 14 hdiutil attach issue with this compressed UDIF.
hdiutil convert "$archive_path" -format UDTO -o "$temporary_base" -quiet
hdiutil attach "$converted_image" -nobrowse -readonly -mountpoint "$mount_point" -quiet

vlc_app="$(find "$mount_point" -maxdepth 2 -name VLC.app -print -quit)"
if [[ -z "$vlc_app" ]]; then
  print -u2 "VLC.app disk görüntüsünde bulunamadı."
  exit 1
fi

rm -rf "$vendor_root"
mkdir -p "$vendor_root/include" "$vendor_root/lib" "$vendor_root/plugins" "$vendor_root/licenses"
ditto "$vlc_app/Contents/MacOS/include" "$vendor_root/include"
ditto "$vlc_app/Contents/MacOS/plugins" "$vendor_root/plugins"
cp "$vlc_app/Contents/MacOS/lib/libvlc.5.dylib" "$vendor_root/lib/libvlc.dylib"
cp "$vlc_app/Contents/MacOS/lib/libvlccore.9.dylib" "$vendor_root/lib/libvlccore.dylib"
find "$mount_point" -maxdepth 3 \( -iname 'COPYING*' -o -iname 'LICENSE*' \) -type f -exec cp {} "$vendor_root/licenses/" \;
print "VLC ${version} SDK hazırlandı: $vendor_root"
