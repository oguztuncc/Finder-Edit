#!/bin/zsh
set -euo pipefail

project_root="${0:A:h:h}"
source_app="$project_root/dist/BuyukListe.app"
target_app="/Applications/BuyukListe.app"

if [[ ! -d "$source_app" ]]; then
  "$project_root/scripts/build.sh"
fi

osascript -e 'tell application id "local.oguztunc.BuyukListe" to quit' 2>/dev/null || true
rm -rf "$target_app"
ditto "$source_app" "$target_app"
pluginkit -a "$target_app/Contents/PlugIns/BuyukListePreview.appex" || true
pluginkit -a "$target_app/Contents/PlugIns/BuyukListeThumbnail.appex" || true
sleep 1
pluginkit -e use -i local.oguztunc.BuyukListe.Preview || true
pluginkit -e use -i local.oguztunc.BuyukListe.Thumbnail || true
qlmanage -r cache >/dev/null 2>&1 || true
open "$target_app"
print "Büyük Liste kuruldu: $target_app"
