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
swiftc -O -target arm64-apple-macos26.0 $flags $here/Sources/**/*.swift -o $app/Contents/MacOS/Guardia
cp $here/Info.plist $app/Contents/Info.plist
# web wallpaper and pet sprites travel inside the bundle
mkdir -p $app/Contents/Resources/wallpaper
cp -R $root/wallpaper/index.html $root/wallpaper/src $root/wallpaper/fonts $root/wallpaper/frames $app/Contents/Resources/wallpaper/
cp -R $here/Resources/pet $app/Contents/Resources/pet
cp -R $here/Resources/maestra $app/Contents/Resources/maestra
# the folder drawing, for icons Guardia puts on new folders by itself
mkdir -p $app/Contents/Resources/icons
cp $root/icons/folder.html $root/icons/folders.js $root/icons/glyphs.js $app/Contents/Resources/icons/
[[ -f $here/Resources/AppIcon.icns ]] && cp $here/Resources/AppIcon.icns $app/Contents/Resources/
# macOS keeps its permissions (App Management, the Desktop) by signature: an ad-hoc one changes
# with every build and loses them, so sign with the "Guardia" certificate when this Mac has one
# (scripts/signing-cert.sh makes it)
if security find-certificate -c Guardia >/dev/null 2>&1; then sign=Guardia; else sign=-; fi
codesign --force --sign $sign --timestamp=none $app >/dev/null
echo "built $app"
