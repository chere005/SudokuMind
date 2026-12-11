#!/bin/bash
# Release lane: test, export, publish the web build, install the Mac app, tag, push.
# dtp and tdtp are the same here: the tests take seconds, so they always run.
#
# Needs a clean `main` whose config/version (project.godot) is not tagged yet, Godot 4.6 with
# the Web and macOS export templates, ssh access to the web host, and the Developer ID certificate.
# Roll back the site by moving /home/protected/sudoku-previous back to /home/public/sudoku.
set -euo pipefail
cd "$(dirname "$0")/.."

godot=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
identity="Developer ID Application: Sean Cheren (2LGYTL3FSJ)"
host=ssh.nyc1.nearlyfreespeech.net
url=https://seancheren.com/sudoku
app=build/mac/SudokuMind.app
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)

[ "$(git branch --show-current)" = main ] || { echo "release from main" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "commit or remove local changes first" >&2; exit 1; }
if git rev-parse -q --verify "refs/tags/$version" >/dev/null; then
  echo "$version is already tagged: bump config/version" >&2; exit 1
fi

echo "== test"
"$godot" --headless --path . -s tests/test.gd

echo "== export $version"
# .gdignore keeps Godot from importing, and packing, its own previous output.
rm -rf build && mkdir -p build/web build/mac && touch build/.gdignore
"$godot" --headless --path . --export-release Web build/web/index.html > build/export-web.log 2>&1
"$godot" --headless --path . --export-release macOS "$app" > build/export-mac.log 2>&1
test -s build/web/index.wasm && test -s build/web/index.pck && test -x "$app/Contents/MacOS/SudokuMind"
# Godot's licence requires its notices to ship with every build.
"$godot" --headless --path . -s tools/notices.gd > build/web/COPYRIGHT.txt
cp build/web/COPYRIGHT.txt "$app/Contents/Resources/"
# The official template is universal; Mac builds here are Apple Silicon only.
lipo "$app/Contents/MacOS/SudokuMind" -thin arm64 -output build/mac/arm64
mv build/mac/arm64 "$app/Contents/MacOS/SudokuMind"
codesign --force --options runtime --timestamp --sign "$identity" "$app"
codesign --verify --deep --strict "$app"

echo "== publish $url/"
# Upload beside the live folder, check it there, then swap; one previous copy is kept.
stage=$(ssh -o BatchMode=yes "$host" 'mktemp -d /home/protected/sudoku-stage.XXXXXXXX')
case "$stage" in
  /home/protected/sudoku-stage.????????) ;;
  *) echo "unexpected stage path: $stage" >&2; exit 1 ;;
esac
trap 'ssh -o BatchMode=yes "$host" rm -rf "$stage"' EXIT
rsync -rptz -e 'ssh -o BatchMode=yes' build/web/ "$host:$stage/"
ssh -o BatchMode=yes "$host" sh -s -- "$stage" <<'REMOTE'
set -eu
stage=$1 live=/home/public/sudoku previous=/home/protected/sudoku-previous
test -s "$stage/index.html" && test -s "$stage/index.wasm" && test -s "$stage/index.pck"
chmod 755 "$stage"
rm -rf "$previous"
if [ -e "$live" ]; then
  test -d "$live" && test ! -L "$live"
  mv "$live" "$previous"
fi
mv "$stage" "$live" || { if [ -d "$previous" ]; then mv "$previous" "$live"; fi; exit 1; }
REMOTE
trap - EXIT
# The release is live only when the site serves the bytes just built.
for f in index.html index.js index.wasm index.pck; do
  served=$(curl -fsS --retry 5 --retry-delay 2 "$url/$f" | shasum -a 256)
  [ "$served" = "$(shasum -a 256 < "build/web/$f")" ] || { echo "$url/$f is not this build" >&2; exit 1; }
done

echo "== install /Applications/SudokuMind.app"
pkill -x SudokuMind || true  # safe: the game saves on every change
rm -rf /Applications/SudokuMind.app
ditto "$app" /Applications/SudokuMind.app
codesign --verify --deep --strict /Applications/SudokuMind.app

echo "== tag and push $version"
git tag "$version"
git push --atomic origin main "$version"
echo "Released $version: $url/"
