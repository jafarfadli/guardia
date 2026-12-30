#!/bin/zsh
# Takes away what earlier versions of Guardia installed and this one no longer has:
# SketchyBar, the ink outlines round windows (JankyBorders) and the paper theme in Spotify.
# Safe to run again; used by install.sh and uninstall.sh. The Homebrew packages stay.
set -uo pipefail
ROOT=${0:A:h:h}
BACKUP=$HOME/.guardia/backup
CONFIG=$HOME/.config

# a folder in ~/.config that is a link into this repository: stop what reads it, put back what was there before
for name in sketchybar borders; do
  dst=$CONFIG/$name
  [[ -L $dst && $(readlink $dst) == $ROOT/dotfiles/$name ]] || continue
  brew services stop felixkratz/formulae/$name >/dev/null 2>&1
  rm $dst
  [[ -f $BACKUP/moved.tsv ]] && while IFS=$'\t' read -r from saved; do
    [[ $from == $dst && -e $saved && ! -e $dst ]] && mv $saved $dst
  done < $BACKUP/moved.tsv
  print -r -- "    $name dilepas"
done

# An update of Spotify already takes the theme away, and the copy Spicetify kept is then of an older Spotify:
# putting that back would break it. Only a Spotify that is changed right now (its page unpacked) is restored.
theme=$CONFIG/spicetify/Themes/Kertas
if [[ -L $theme ]]; then
  if [[ -d ${GUARDIA_SPOTIFY:-/Applications/Spotify.app}/Contents/Resources/Apps/xpui ]] && command -v spicetify >/dev/null; then
    spicetify restore >/dev/null 2>&1
  fi
  rm $theme
  print -r -- "    tema Spotify dilepas"
fi
exit 0
