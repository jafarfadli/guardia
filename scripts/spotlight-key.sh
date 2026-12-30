#!/bin/zsh
# Who has ⌘Space. macOS keeps its own shortcuts in com.apple.symbolichotkeys; Spotlight's is number 64.
#   swap     Spotlight moves to ⌃Space, which leaves ⌘Space for Guardia's island
#   restore  puts back what was there before the first swap
#   show     who has it now
# Both work at once, without logging out.
set -euo pipefail
DOMAIN=com.apple.symbolichotkeys
BACKUP=$HOME/.guardia/backup/spotlight-key.plist
APPLY=/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings

edit() { # what: read the settings, change entry 64, write them back
  local tmp=$(mktemp -d)
  defaults export $DOMAIN $tmp/keys.plist
  /usr/bin/python3 - $1 $tmp/keys.plist $BACKUP <<'PY'
import os, plistlib, sys
what, path, backup = sys.argv[1:]
with open(path, 'rb') as f: keys = plistlib.load(f)
table = keys.setdefault('AppleSymbolicHotKeys', {})
if what == 'swap':
    if not os.path.exists(backup):
        os.makedirs(os.path.dirname(backup), exist_ok=True)
        with open(backup, 'wb') as f: plistlib.dump({'had': '64' in table, 'entry': table.get('64', {})}, f)
    # 49 is the space bar, 262144 the control key
    table['64'] = {'enabled': True, 'value': {'type': 'standard', 'parameters': [65535, 49, 262144]}}
else:
    with open(backup, 'rb') as f: old = plistlib.load(f)
    if old['had']: table['64'] = old['entry']
    else: table.pop('64', None)
with open(path, 'wb') as f: plistlib.dump(keys, f)
PY
  defaults import $DOMAIN $tmp/keys.plist
  rm -r $tmp
  $APPLY -u >/dev/null 2>&1 || true
}

case ${1:-show} in
  swap) edit swap ;;
  restore) [[ -f $BACKUP ]] || exit 0; edit restore; rm $BACKUP ;;
  show) ;;
  *) print -r -- "pakai: spotlight-key.sh swap | restore | show"; exit 1 ;;
esac
defaults export $DOMAIN - | /usr/bin/python3 -c '
import plistlib, sys
e = plistlib.loads(sys.stdin.buffer.read()).get("AppleSymbolicHotKeys", {}).get("64")
mods = (e or {}).get("value", {}).get("parameters", [0, 49, 1048576])[2]
name = "".join(s for bit, s in ((262144, "⌃"), (524288, "⌥"), (131072, "⇧"), (1048576, "⌘")) if mods & bit) + "Space"
print("Spotlight:", name if e is None or e.get("enabled") else "mati")'
