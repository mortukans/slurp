#!/bin/sh
# Builds a complete Xcode project folder for Slurp! from this package. Run it on a Mac from anywhere:
#   08_IOS_STARTER/make-app.sh <new folder> <bundle id>
#   08_IOS_STARTER/make-app.sh ~/Desktop/SlurpApp com.yourstudio.slurp
# Then: cd <new folder> && xcodegen generate && open Slurp.xcodeproj
set -e
[ $# -eq 2 ] || { sed -n '2,5p' "$0"; exit 1; }
dest="$1"; bundle="$2"; export bundle
here=$(cd "$(dirname "$0")" && pwd); pack=$(cd "$here/.." && pwd)
sh "$here/GameKitLite/tools/new-game.sh" Slurp "Slurp!" "$bundle" "$dest"
# our board instead of the example
rm -f "$dest/App/GameApp.swift" "$dest/App/ExampleBoard.swift"
mkdir -p "$dest/Game" "$dest/GameTests"
cp -R "$here/Game/Rules" "$here/Game/Board" "$here/Game/App" "$dest/Game/"
cp "$here/Game/Tests/"*.swift "$here/Game/Tests/"*.json "$dest/GameTests/"
perl -pe 's/com\.example\.game/$ENV{bundle}/g' "$here/Game/Project/Products.storekit" > "$dest/Products.storekit"
# data, pictures, sound, fonts
cp "$here/Game/Resources/"* "$dest/Resources/"
cp "$pack/04_LEVELS/levels.json" "$dest/Resources/"
cp "$pack/09_AUDIO/"*.m4a "$dest/Resources/audio/"
cp "$pack/05_ART/fonts/"dynapuff-700.ttf "$pack/05_ART/fonts/"nunito-800.ttf "$pack/05_ART/fonts/"nunito-900.ttf "$dest/Resources/fonts/"
rm -rf "$dest/Resources/Assets.xcassets"
cp -R "$pack/05_ART/Assets.xcassets" "$dest/Resources/"
# tell the project about the new folders and give the tests the rules and the data
perl -0pi -e 's/(sources:\n\s+- path: App\n)/$1      - path: Game\n/; s/(\s+- path: GameKitLite\/Tests\n)/$1      - path: Game\/Rules\n      - path: GameTests\n      - path: Resources\/levels.json\n        buildPhase: resources\n      - path: Resources\/engine.js\n        buildPhase: resources\n      - path: Resources\/gen.js\n        buildPhase: resources\n/' "$dest/project.yml"
grep -q "path: Game$" "$dest/project.yml" && grep -q "path: GameTests" "$dest/project.yml" || { echo "project.yml was not changed as expected. Add Game and GameTests by hand."; exit 1; }
echo "Slurp! project created in $dest"
echo "Next: cd \"$dest\" && xcodegen generate"
