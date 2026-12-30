#!/bin/zsh
# Builds Guardia.app with the Command Line Tools' swiftc.
set -euo pipefail
here=${0:A:h}
root=${here:h}
build=$root/build/app
app=$build/Guardia.app
mkdir -p $build
source $here/swift-flags.sh $build
rm -rf $app
mkdir -p $app/Contents/MacOS $app/Contents/Resources
# whole module at once, machine code on four cores: half the time of one core
swiftc -O -wmo -num-threads 4 -target arm64-apple-macos26.0 $flags $here/Sources/**/*.swift -o $app/Contents/MacOS/Guardia
cp $here/Info.plist $app/Contents/Info.plist
# the room at four times of day, the cats
cp -R $here/Resources/room $here/Resources/pet $here/Resources/maestra $here/Resources/cursor $app/Contents/Resources/
# the folder drawing, for icons Guardia puts on new folders by itself, with the ink it is drawn with
mkdir -p $app/Contents/Resources/icons $app/Contents/Resources/wallpaper/{src,fonts}
cp $root/icons/folder.html $root/icons/folders.js $root/icons/glyphs.js $app/Contents/Resources/icons/
cp $root/wallpaper/src/{ink,math,tokens.gen}.js $app/Contents/Resources/wallpaper/src/
cp $root/wallpaper/fonts/AlfaSlabOne-latin.woff2 $app/Contents/Resources/wallpaper/fonts/
[[ -f $here/Resources/AppIcon.icns ]] && cp $here/Resources/AppIcon.icns $app/Contents/Resources/
# macOS keeps its permissions (App Management, the Desktop) by signature: an ad-hoc one changes
# with every build and loses them, so sign with the "Guardia" certificate when this Mac has one
# (scripts/signing-cert.sh makes it)
if security find-certificate -c Guardia >/dev/null 2>&1; then sign=Guardia; else sign=-; fi
codesign --force --sign $sign --timestamp=none $app >/dev/null
echo "built $app"
