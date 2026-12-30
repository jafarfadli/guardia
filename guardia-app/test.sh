#!/bin/zsh
# Tests of the parts that need no screen (search, usage, keys), compiled into one small program.
set -euo pipefail
here=${0:A:h}
build=${here:h}/build/tests
mkdir -p $build
source $here/swift-flags.sh $build
swiftc -O -target arm64-apple-macos26.0 $flags $here/Sources/Search/{Match,SearchIndex,Usage}.swift $here/Sources/Notes.swift $here/Sources/Island/IslandKeys.swift $here/Tests/*.swift -o $build/tests
$build/tests
