import Foundation
import SwiftData

/// A person you play with. Host-owned, lightweight — just a name plus metadata
/// that powers autocomplete and the "last played" hint. Not an account.
@Model
final class Player {
    @Attribute(.unique) var name: String
    var createdAt: Date
    var lastPlayedAt: Date?
    /// Pinned players float to the top of the bench.
    var isPinned: Bool = false
    /// Chosen avatar accent as a 6-digit hex string; nil falls back to brand lime.
    var accentHex: String?

    init(name: String, createdAt: Date = .now, lastPlayedAt: Date? = nil,
         isPinned: Bool = false, accentHex: String? = nil) {
        self.name = name
        self.createdAt = createdAt
        self.lastPlayedAt = lastPlayedAt
        self.isPinned = isPinned
        self.accentHex = accentHex
    }
}
