#!/bin/zsh
# Guardia: installs the whole desktop (safe to run again). Undo everything with ./uninstall.sh.
set -euo pipefail
ROOT=${0:A:h}
STATE=$HOME/.guardia
BACKUP=$STATE/backup

# The app used to be called Kamar: carry its backups and settings over, and take it down.
if [[ -d $HOME/.kamar && ! -e $STATE ]]; then
  mv $HOME/.kamar $STATE
  [[ -f $BACKUP/moved.tsv ]] && sed -i '' "s|$HOME/.kamar/|$STATE/|g" $BACKUP/moved.tsv
fi
launchctl bootout gui/$UID/id.kamar.app 2>/dev/null || true
rm -f $HOME/Library/LaunchAgents/id.kamar.app.plist
pkill -x Kamar 2>/dev/null || true
rm -rf $HOME/Applications/Kamar.app
if defaults read id.kamar.app >/dev/null 2>&1 && ! defaults read id.guardia.app >/dev/null 2>&1; then
  defaults export id.kamar.app - | defaults import id.guardia.app -
  defaults delete id.kamar.app >/dev/null 2>&1 || true
fi
mkdir -p $BACKUP

say() { print -r -- "==> $*" }
note() { print -r -- "    $*" }

command -v brew >/dev/null || { echo "Homebrew dibutuhkan: https://brew.sh"; exit 1 }

# ------------------------------------------------------------------ 1. packages
say "Memasang paket lewat Homebrew"
brew trust --formula felixkratz/formulae/borders >/dev/null 2>&1 || true
brew bundle --file="$ROOT/Brewfile" --no-upgrade

# ------------------------------------------------------------------ 2. the Guardia app
say "Membangun app Guardia (wallpaper hidup, island, kucing)"
"$ROOT/guardia-app/build.sh"
mkdir -p $HOME/Applications
# stop the agent first, or launchd relaunches Guardia mid-copy and macOS locks the bundle
launchctl bootout gui/$UID/id.guardia.app 2>/dev/null || true
pkill -x Guardia 2>/dev/null || true
sleep 1
rm -rf $HOME/Applications/Guardia.app
cp -R "$ROOT/build/app/Guardia.app" $HOME/Applications/
# macOS 26 frames a bundle icon it considers old-style in a grey square; a custom icon shows as drawn
mkdir -p $STATE/icons
sips -s format png "$ROOT/guardia-app/Resources/AppIcon.icns" --out $STATE/icons/guardia.png >/dev/null
print -r -- "{\"repo\":\"$ROOT\",\"apps\":[{\"id\":\"guardia\",\"name\":\"Guardia\",\"app\":\"$HOME/Applications/Guardia.app\",\"png\":\"$STATE/icons/guardia.png\"}]}" > $STATE/icons/self.json
$HOME/Applications/Guardia.app/Contents/MacOS/Guardia --set-icons $STATE/icons/self.json >/dev/null || true

# ------------------------------------------------------------------ 3. dotfiles
# symlinks into this folder; whatever was there before moves to ~/.guardia/backup
link() {
  local src=$1 dst=$2
  mkdir -p ${dst:h}
  if [[ -L $dst ]]; then rm $dst
  elif [[ -e $dst ]]; then
    local saved=$BACKUP/${dst:t}.$(date +%s)
    mv $dst $saved
    print -r -- "$dst	$saved" >> $BACKUP/moved.tsv
  fi
  ln -s $src $dst
  print -r -- "$dst" >> $BACKUP/links.txt
}
# SketchyBar was retired (the island shows the time and battery now): undo its link and service
if [[ -L $HOME/.config/sketchybar && $(readlink $HOME/.config/sketchybar) == $ROOT/dotfiles/sketchybar ]]; then
  brew services stop felixkratz/formulae/sketchybar >/dev/null 2>&1 || true
  rm $HOME/.config/sketchybar
  if [[ -f $BACKUP/moved.tsv ]]; then
    while IFS=$'\t' read -r dst saved; do
      [[ $dst == $HOME/.config/sketchybar && -e $saved && ! -e $dst ]] && mv $saved $dst
    done < $BACKUP/moved.tsv
  fi
fi
say "Menautkan config (borders, Ghostty)"
link $ROOT/dotfiles/borders $HOME/.config/borders
link $ROOT/dotfiles/ghostty $HOME/.config/ghostty

# ------------------------------------------------------------------ 4. macOS settings
save_default() { # domain key: remember the original value once
  local f=$BACKUP/defaults.tsv
  [[ -f $f ]] && grep -q "^$1	$2	" $f && return 0
  local v
  v=$(defaults read $1 $2 2>/dev/null) || v="__unset__"
  print -r -- "$1	$2	$v" >> $f
}
say "Menyembunyikan menu bar macOS (muncul saat kursor ke atas) dan aksen hangat"
save_default -g _HIHideMenuBar
save_default -g AppleAccentColor
save_default -g AppleHighlightColor
defaults write -g _HIHideMenuBar -bool true
defaults write -g AppleAccentColor -int 1
defaults write -g AppleHighlightColor -string "0.968627 0.831373 0.588235 Other"
# on macOS 26 the defaults key alone does not take effect; System Events applies it live
osascript -e 'tell application "System Events" to tell dock preferences to set autohide menu bar to false' >/dev/null 2>&1 || true
osascript -e 'tell application "System Events" to tell dock preferences to set autohide menu bar to true' >/dev/null 2>&1 || true
killall SystemUIServer 2>/dev/null || true

say "Menukar ⌘Space: sekarang membuka island, Spotlight pindah ke ⌃Space"
"$ROOT/scripts/spotlight-key.sh" swap || note "Gagal; island tetap bisa dibuka dengan ⌃Space atau klik."

# ------------------------------------------------------------------ 5. window borders
say "Menyalakan JankyBorders"
brew services restart felixkratz/formulae/borders >/dev/null

# ------------------------------------------------------------------ 6. Guardia at login
say "Menjalankan Guardia sekarang dan setiap login"
plist=$HOME/Library/LaunchAgents/id.guardia.app.plist
mkdir -p ${plist:h}
cat > $plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>id.guardia.app</string>
  <key>ProgramArguments</key><array><string>$HOME/Applications/Guardia.app/Contents/MacOS/Guardia</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>ProcessType</key><string>Interactive</string>
</dict>
</plist>
PLIST
launchctl bootout gui/$UID/id.guardia.app 2>/dev/null || true
launchctl bootstrap gui/$UID $plist

# the same room as the system picture (lock screen, Mission Control)
$HOME/Applications/Guardia.app/Contents/MacOS/Guardia --set-wallpaper $ROOT/dotfiles/wallpaper/kamar-sore.jpg || true

# ------------------------------------------------------------------ 7. VS Code
CODE="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
if [[ -x $CODE ]]; then
  say "Memasang tema Guardia Hitam untuk VS Code"
  mkdir -p $ROOT/build
  (cd $ROOT/dotfiles/vscode/guardia-theme && npx --yes @vscode/vsce@3 package --allow-missing-repository --skip-license -o $ROOT/build/guardia-theme.vsix >/dev/null)
  "$CODE" --install-extension $ROOT/build/guardia-theme.vsix --force >/dev/null
  node $ROOT/scripts/vscode-settings.mjs apply
  # the paper themes this one replaces
  for old in guardia.kertas-theme kamar.kertas-theme; do "$CODE" --uninstall-extension $old >/dev/null 2>&1 || true; done
fi

# ------------------------------------------------------------------ 8. Spotify
if [[ -d /Applications/Spotify.app ]] && command -v spicetify >/dev/null; then
  say "Memberi Spotify tema Kertas (Spicetify; Spotify akan dibuka ulang)"
  spicetify >/dev/null 2>&1 || true   # first run writes its config
  mkdir -p $HOME/.config/spicetify/Themes
  rm -rf $HOME/.config/spicetify/Themes/Kertas
  ln -s $ROOT/dotfiles/spicetify/Kertas $HOME/.config/spicetify/Themes/Kertas
  scheme=sore; [[ "$(defaults read -g AppleInterfaceStyle 2>/dev/null)" == Dark ]] && scheme=malam
  spicetify config current_theme Kertas color_scheme $scheme inject_css 1 replace_colors 1 >/dev/null
  spicetify backup apply >/dev/null 2>&1 || spicetify apply >/dev/null 2>&1 || note "Spicetify gagal; coba jalankan 'spicetify backup apply' manual."
fi

# ------------------------------------------------------------------ 9. Chrome (manual: Chrome only loads local themes by hand)
say "Selesai."
note "Chrome: buka chrome://extensions, nyalakan Developer mode, Load unpacked, pilih:"
note "  $ROOT/dotfiles/chrome/kertas-theme"
note "Terminal baru: buka Ghostty (tema Guardia Hitam sudah terpasang)."
note "Batalkan semua: $ROOT/uninstall.sh"
