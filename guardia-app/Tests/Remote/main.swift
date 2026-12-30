import Foundation

// The same program plays the other app: Remote --serve <socket> <how>
if CommandLine.arguments.count == 4, CommandLine.arguments[1] == "--serve" { serve(CommandLine.arguments[2], CommandLine.arguments[3]) }
chessTests(); transcriptTests(); remoteTests()
finish()
