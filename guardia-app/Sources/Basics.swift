// Shared by the views and by the parts that are tested without them.

/// What a colour means; the colours themselves are in Island/UI.swift.
enum Tint: Equatable { case text, soft, red, green, orange }

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
