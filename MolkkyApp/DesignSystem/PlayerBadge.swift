import SwiftUI
import SwiftData

/// An `InitialsBadge` wearing the accent the player picked on the bench. Games only
/// store a player's name, so the accent is looked up by name; anyone no longer on
/// the bench falls back to the default lime.
struct PlayerBadge: View {
    let name: String
    var highlighted: Bool
    var size: CGFloat
    @Query private var matches: [Player]

    init(name: String, highlighted: Bool = false, size: CGFloat = 40) {
        self.name = name
        self.highlighted = highlighted
        self.size = size
        _matches = Query(filter: #Predicate<Player> { $0.name == name })
    }

    var body: some View {
        InitialsBadge(name: name, highlighted: highlighted, size: size,
                      tint: matches.first?.accentColor)
    }
}
