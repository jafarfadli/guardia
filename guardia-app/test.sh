#!/bin/zsh
# Tests of the parts that need no screen, as three small programs built and run side by side:
# Search (search, usage, keys), Board (the notes, their layout, the print) and Remote (another app
# that the island drives, played by the test itself).
set -euo pipefail
here=${0:A:h}
build=${here:h}/build/tests
mkdir -p $build
source $here/swift-flags.sh $build
src=$here/Sources
search=($src/Search/{Match,SearchIndex,Usage}.swift $src/Island/IslandKeys.swift)
board=($src/NoteStyle.swift $src/Board/{Stickies,NoteLines,BoardLayout,Month}.swift $src/Room/Grade.swift $src/Pointer.swift)
remote=($src/Remote/*.swift $src/Basics.swift)
# the first two are timed, so they are optimised
typeset -A level=(Search -O Board -O Remote -Onone)
run() { # run <name> <files…>: built again only when one of its files changed, always run
  local name=$1; shift
  local files=($@ $here/Tests/Check.swift $here/Tests/$name/*.swift)
  if [[ ! -x $build/$name || -n $(find $files $here/test.sh -newer $build/$name) ]]; then
    swiftc $level[$name] -target arm64-apple-macos26.0 $flags $files -o $build/$name || return 1
  fi
  $build/$name $here
}
run Search $search > $build/search.txt 2>&1 & a=$!
run Board $board > $build/board.txt 2>&1 & b=$!
run Remote $remote > $build/remote.txt 2>&1 & c=$!
bad=0
wait $a || bad=1
wait $b || bad=1
wait $c || bad=1
for f in search board remote; do print -- "── $f"; cat $build/$f.txt; done
exit $bad
