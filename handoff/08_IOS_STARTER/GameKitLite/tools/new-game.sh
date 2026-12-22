#!/bin/sh
# Makes an app folder from the template.
#   tools/new-game.sh <AppName> <"Title on the phone"> <bundle.id> <new folder>
#   tools/new-game.sh Slurp "Slurp!" com.mystudio.slurp ../../games/slurp/ios
# AppName: letters and digits only. Works on macOS and Linux.
set -e
[ $# -eq 4 ] || { sed -n '2,5p' "$0"; exit 1; }
app="$1"; title="$2"; bundle="$3"; dest="$4"
case "$app" in *[!A-Za-z0-9]*|"") echo "AppName: letters and digits only"; exit 1;; esac
case "$bundle" in *[!A-Za-z0-9.-]*|"") echo "bundle.id: letters, digits, dots and hyphens only"; exit 1;; esac
case "$title" in *[\"\\\<\>\&]*|"") echo "Title: no quotes, backslashes, <, > or &"; exit 1;; esac
[ ! -e "$dest" ] || { echo "$dest already exists"; exit 1; }
kit=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$dest/GameKitLite" "$dest/Resources/audio" "$dest/Resources/fonts"
cp -R "$kit/Template/." "$dest/"
cp -R "$kit/Sources" "$kit/Tests" "$dest/GameKitLite/"
export app title bundle
find "$dest" -type f \( -name '*.yml' -o -name '*.swift' -o -name '*.plist' -o -name '*.storekit' \) -exec \
  perl -pi -e 's/GAME_TITLE/$ENV{title}/g; s/GAME_APP/$ENV{app}/g; s/com\.example\.game/$ENV{bundle}/g' {} +
perl -pi -e 's/^(\s+CFBundleDisplayName: ).*/$1"$ENV{title}"/' "$dest/project.yml"
echo "Created $dest"
echo "Next: put levels.json, tokens.json, art, audio and fonts into Resources, then run: xcodegen generate"
