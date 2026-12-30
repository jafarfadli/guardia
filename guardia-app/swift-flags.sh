# Sets `flags` for swiftc; $1 is a folder for the overlay.
# The CLT on this Mac carries a stale usr/include/swift/module.modulemap that redefines
# SwiftBridging; a VFS overlay hides it from the compiler without touching the system.
flags=()
if [[ -f /Library/Developer/CommandLineTools/usr/include/swift/bridging.modulemap && -f /Library/Developer/CommandLineTools/usr/include/swift/module.modulemap ]]; then
  : > $1/empty.modulemap
  cat > $1/overlay.yaml <<YAML
{ "version": 0, "case-sensitive": "false", "roots": [ { "type": "directory", "name": "/Library/Developer/CommandLineTools/usr/include/swift",
  "contents": [ { "type": "file", "name": "module.modulemap", "external-contents": "$1/empty.modulemap" } ] } ] }
YAML
  flags=(-vfsoverlay $1/overlay.yaml -Xcc -ivfsoverlay -Xcc $1/overlay.yaml)
fi
