import SwiftUI
import SwiftData

// MARK: - Avatar accents

/// Curated, on-brand avatar accents a player can wear (first is the default lime).
enum PlayerAccent {
    static let options: [UInt] = [
        0xE6FF4B, // lime (default)
        0x0C3B2E, // forest
        0x0B4550, // teal
        0xE4572E, // clay
        0xD9A441, // gold
        0xB5476B, // berry
        0x3E7CB1, // sky
        0x9BB4A7  // sage
    ]
    static func hexString(_ value: UInt) -> String { String(format: "%06X", value) }
    static func color(_ hex: String?) -> Color? {
        guard let hex, let value = UInt(hex, radix: 16) else { return nil }
        return Color(hex: value)
    }
}

extension Player {
    /// Chosen avatar accent, or nil to fall back to the app's lime.
    var accentColor: Color? { PlayerAccent.color(accentHex) }
}

// MARK: - Sorting

private enum PlayerSort: String, CaseIterable, Identifiable {
    case az = "A–Z"
    case recent = "Recently played"
    case mostGames = "Most games"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .az: return "textformat"
        case .recent: return "clock"
        case .mostGames: return "trophy"
        }
    }
}

private struct PlayerSection: Identifiable {
    let id: String
    let title: String?
    let players: [Player]
}

private enum ManageSheet: Identifiable {
    case rename(Player)
    case merge([Player])
    var id: String {
        switch self {
        case .rename(let p): return "rename-\(p.name)"
        case .merge: return "merge"
        }
    }
}

// MARK: - Manage Players (the bench)

struct ManagePlayersView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Player.name) private var players: [Player]
    @Query private var games: [Game]
    @Binding var path: [GameFlow]

    @State private var search = ""
    @State private var draft = ""
    @State private var addError: String?
    @State private var sort: PlayerSort = .az

    @State private var selecting = false
    @State private var selected: Set<PersistentIdentifier> = []

    @State private var activeSheet: ManageSheet?
    @State private var pendingDelete: Player?

    var body: some View {
        let stats = statsByName
        return VStack(spacing: 0) {
            topBar
            ScreenTitle(title: "Players", subtitle: benchSubtitle)
                .padding(.horizontal, 22)
                .padding(.bottom, 10)

            if players.isEmpty {
                emptyState
            } else {
                if !selecting { addRow }
                searchRow
                if filtered.isEmpty {
                    noResults
                } else {
                    list(stats: stats)
                }
            }

            if selecting { selectionBar }
        }
        .macTypingBarRoom()
        .background(MolkkyBackground())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .rename(let player):
                RenamePlayerSheet(player: player, takenNames: otherNames(excluding: player)) { newName in
                    performRename(player, to: newName)
                }
                .presentationDetents([.height(230)])
            case .merge(let group):
                MergePlayersSheet(players: group) { survivorName in
                    performMerge(group, into: survivorName)
                }
                .presentationDetents([.medium])
            }
        }
        .confirmationDialog(
            "Remove \(pendingDelete?.name ?? "player") from the bench?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { player in
            Button("Remove \(player.name)", role: .destructive) { performDelete(player) }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: { _ in
            Text("Their past games stay on the record — they just leave your pickable bench.")
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 8) {
            chip("chevron.left", "Back") { dismiss() }
            Spacer()
            sortMenu
            chip(selecting ? "checkmark.circle.fill" : "checkmark.circle",
                 selecting ? "Done" : "Select") {
                withAnimation { selecting.toggle(); if !selecting { selected.removeAll() } }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private var sortMenu: some View {
        Menu {
            ForEach(PlayerSort.allCases) { opt in
                Button {
                    withAnimation { sort = opt }
                } label: {
                    Label(opt.rawValue, systemImage: sort == opt ? "checkmark" : opt.symbol)
                }
            }
        } label: {
            chipLabel("arrow.up.arrow.down", "Sort")
        }
    }

    private func chip(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { chipLabel(symbol, title) }.buttonStyle(.plain)
    }

    private func chipLabel(_ symbol: String, _ title: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold))
            Text(title).font(.suseSemiBold(13))
        }
        .foregroundStyle(Palette.cream)
        .padding(.horizontal, 13).padding(.vertical, 9)
        .background(Palette.cream.opacity(0.06), in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Palette.cream.opacity(0.14), lineWidth: 1))
    }

    // MARK: Add

    private var addRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 9) {
                TextField("", text: $draft, prompt: Text("Add a player…").foregroundColor(Palette.sage))
                    .font(.suseSemiBold(16))
                    .foregroundStyle(Palette.cream)
                    .padding(15)
                    .background(Palette.cream.opacity(0.07), in: RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(Palette.cream.opacity(0.16), lineWidth: 1))
                    .autocorrectionDisabled(true)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .onChange(of: draft) { _, _ in addError = nil }
                    .onSubmit { commitAdd() }
                Button { commitAdd() } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Palette.forest)
                        .frame(width: 52, height: 52)
                        .background(Palette.lime, in: RoundedRectangle(cornerRadius: 13))
                }
                .buttonStyle(.plain)
            }
            if let addError {
                Text(addError)
                    .font(.suseExtraLight(12.5)).foregroundStyle(Palette.danger)
                    .padding(.leading, 4)
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 10)
    }

    // MARK: Search

    private var searchRow: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(Palette.sage)
            TextField("", text: $search, prompt: Text("Search the bench").foregroundColor(Palette.sage))
                .font(.suseSemiBold(14))
                .foregroundStyle(Palette.cream)
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16)).foregroundStyle(Palette.sage)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 15).padding(.trailing, 6)
        .frame(height: 42)
        .background(Palette.cream.opacity(0.04), in: RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Palette.cream.opacity(0.12), lineWidth: 1))
        .padding(.horizontal, 22)
        .padding(.bottom, 10)
    }

    // MARK: List

    private func list(stats: [String: LeaderboardStat]) -> some View {
        List {
            ForEach(sections) { section in
                Section {
                    ForEach(section.players, id: \.persistentModelID) { player in
                        row(player, stats: stats)
                    }
                } header: {
                    if let title = section.title {
                        Text(title)
                            .font(.suseSemiBold(12)).textCase(.uppercase).tracking(1.2)
                            .foregroundStyle(Palette.sage)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 24, for: .scrollContent)   // last row clears the bottom edge
        .scrollDismissesKeyboard(.immediately)
    }

    private func row(_ player: Player, stats: [String: LeaderboardStat]) -> some View {
        let id = player.persistentModelID
        let isSelected = selected.contains(id)
        return Button {
            if selecting {
                toggle(player)
            } else {
                path.append(.playerDetail(id))
            }
        } label: {
            HStack(spacing: 12) {
                if selecting {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20))
                        .foregroundStyle(isSelected ? Palette.lime : Palette.sage)
                }
                InitialsBadge(name: player.name, size: 40, tint: player.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(player.name)
                            .font(.suseSemiBold(16)).foregroundStyle(Palette.cream).lineLimit(1)
                        if player.isPinned {
                            Image(systemName: "pin.fill").font(.system(size: 10)).foregroundStyle(Palette.lime)
                        }
                    }
                    Text(subtitle(for: player, stats: stats))
                        .font(.suseExtraLight(12)).foregroundStyle(Palette.sage)
                }
                Spacer()
                if !selecting {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Palette.sage)
                }
            }
            .contentShape(Rectangle())   // the whole row is tappable, not just the text
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
        .listRowBackground(rowBackground(highlighted: isSelected))
        .listRowSeparator(.hidden)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) { pendingDelete = player } label: {
                Label("Delete", systemImage: "trash")
            }
            Button { activeSheet = .rename(player) } label: {
                Label("Rename", systemImage: "pencil")
            }.tint(Palette.teal)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button { togglePin(player) } label: {
                Label(player.isPinned ? "Unpin" : "Pin",
                      systemImage: player.isPinned ? "pin.slash" : "pin")
            }.tint(Palette.pineLift)
        }
    }

    private func rowBackground(highlighted: Bool) -> some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(highlighted ? Palette.pineLift : Palette.pine)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Palette.lime.opacity(highlighted ? 0.5 : 0.14), lineWidth: 1)
            )
            .padding(.vertical, 4)
    }

    // MARK: Selection bar

    private var selectionBar: some View {
        HStack(spacing: 10) {
            Text("\(selected.count) selected")
                .font(.suseSemiBold(13)).foregroundStyle(Palette.sage)
            Spacer()
            if selected.count >= 2 {
                Button { activeSheet = .merge(selectedPlayers) } label: {
                    Label("Merge", systemImage: "arrow.triangle.merge")
                        .font(.suseSemiBold(14)).foregroundStyle(Palette.cream)
                        .padding(.horizontal, 14).padding(.vertical, 11)
                        .background(Palette.cream.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.cream.opacity(0.14), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            Button { startGame(selectedPlayers) } label: {
                Text("Start game")
                    .font(.suseExtraBold(15)).foregroundStyle(Palette.forest)
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .background(Palette.lime, in: RoundedRectangle(cornerRadius: 12))
                    .opacity(selected.count >= 2 ? 1 : 0.5)
            }
            .buttonStyle(.plain)
            .disabled(selected.count < 2)
        }
        .padding(.horizontal, 22)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .background(Palette.forestDeep)
    }

    // MARK: Empty / no-results

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "person.2.badge.plus")
                .font(.system(size: 44)).foregroundStyle(Palette.sage)
            Text("Your bench is empty")
                .font(.suseExtraBold(18)).foregroundStyle(Palette.cream)
            Text("Add the people you play with above, or start a game — new names land here automatically.")
                .font(.suseExtraLight(14)).foregroundStyle(Palette.sage)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .top) { addRow.padding(.top, 4) }
    }

    private var noResults: some View {
        VStack(spacing: 6) {
            Spacer()
            Text("No players match “\(search)”.")
                .font(.suseSemiBold(15)).foregroundStyle(Palette.cream)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Derived data

    private var benchSubtitle: String {
        let n = players.count
        return "\(n) on the bench · tap to manage"
    }

    private var statsByName: [String: LeaderboardStat] {
        Dictionary(LeaderboardStat.build(players: players, games: games).map { ($0.name, $0) },
                   uniquingKeysWith: { first, _ in first })
    }

    private var filtered: [Player] {
        let term = search.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return players }
        return players.filter { $0.name.localizedStandardContains(term) }   // ignores case + accents
    }

    private var selectedPlayers: [Player] {
        players.filter { selected.contains($0.persistentModelID) }
    }

    private var sections: [PlayerSection] {
        let base = filtered
        if sort == .az {
            var result: [PlayerSection] = []
            let pinned = base.filter { $0.isPinned }.sorted(by: nameAscending)
            if !pinned.isEmpty {
                result.append(PlayerSection(id: "★", title: "Pinned", players: pinned))
            }
            let grouped = Dictionary(grouping: base.filter { !$0.isPinned }) { letter(for: $0.name) }
            for key in grouped.keys.sorted() {
                result.append(PlayerSection(id: key, title: key,
                                            players: grouped[key]!.sorted(by: nameAscending)))
            }
            return result
        } else {
            let pinned = sortedByMetric(base.filter { $0.isPinned })
            let rest = sortedByMetric(base.filter { !$0.isPinned })
            return [PlayerSection(id: "all", title: nil, players: pinned + rest)]
        }
    }

    private func sortedByMetric(_ list: [Player]) -> [Player] {
        switch sort {
        case .az:
            return list.sorted(by: nameAscending)
        case .recent:
            return list.sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
        case .mostGames:
            return list.sorted {
                let a = statsByName[$0.name]?.gamesPlayed ?? 0
                let b = statsByName[$1.name]?.gamesPlayed ?? 0
                return a == b ? nameAscending($0, $1) : a > b
            }
        }
    }

    private func nameAscending(_ a: Player, _ b: Player) -> Bool {
        a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
    }

    private func letter(for name: String) -> String {
        guard let first = name.trimmingCharacters(in: .whitespaces).first else { return "#" }
        // File accented names under their base letter: Åke → A, Östen → O.
        let s = String(first).folding(options: .diacriticInsensitive, locale: nil).uppercased()
        return s.range(of: "^[A-Z]$", options: .regularExpression) != nil ? s : "#"
    }

    private func subtitle(for player: Player, stats: [String: LeaderboardStat]) -> String {
        let count = stats[player.name]?.gamesPlayed ?? 0
        guard count > 0 else { return "No games yet" }
        let base = "\(count) game\(count == 1 ? "" : "s")"
        if let last = player.lastPlayedAt {
            return base + " · " + last.formatted(.relative(presentation: .named))
        }
        return base
    }

    // MARK: Actions

    private func commitAdd() {
        let name = draft.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        guard !players.contains(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) else {
            addError = "\(name) is already on the bench."
            return
        }
        withAnimation {
            context.insert(Player(name: name))
            try? context.save()
            draft = ""
            addError = nil
            search = ""   // so the new player is visible
        }
    }

    private func toggle(_ player: Player) {
        let id = player.persistentModelID
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func togglePin(_ player: Player) {
        withAnimation { player.isPinned.toggle() }
        try? context.save()
    }

    private func performRename(_ player: Player, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != player.name else { return }
        // Guard against colliding with a different existing player.
        guard !players.contains(where: {
            $0.persistentModelID != player.persistentModelID &&
            $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame
        }) else { return }
        renameAcrossHistory(from: player.name, to: trimmed)
        player.name = trimmed
        try? context.save()
    }

    private func performDelete(_ player: Player) {
        selected.remove(player.persistentModelID)
        context.delete(player)
        try? context.save()
        pendingDelete = nil
    }

    private func performMerge(_ group: [Player], into survivorName: String) {
        let names = Set(group.map { $0.name })
        for game in games {
            for seat in game.participants where names.contains(seat.name) {
                seat.name = survivorName
            }
            if let w = game.winnerName, names.contains(w) { game.winnerName = survivorName }
        }
        let survivor = group.first { $0.name == survivorName } ?? group.first
        if let survivor {
            survivor.name = survivorName
            if let maxLast = group.compactMap({ $0.lastPlayedAt }).max() {
                survivor.lastPlayedAt = maxLast
            }
            if group.contains(where: { $0.isPinned }) { survivor.isPinned = true }
            // Keep the survivor's own color; otherwise inherit one from the group.
            survivor.accentHex = survivor.accentHex ?? group.lazy.compactMap { $0.accentHex }.first
            for other in group where other.persistentModelID != survivor.persistentModelID {
                context.delete(other)
            }
        }
        try? context.save()
        withAnimation { selected.removeAll(); selecting = false }
    }

    private func startGame(_ group: [Player]) {
        guard group.count >= 2 else { return }
        path.append(.setup(seedNames: group.sorted(by: nameAscending).map { $0.name }))
    }

    private func otherNames(excluding player: Player) -> Set<String> {
        Set(players
            .filter { $0.persistentModelID != player.persistentModelID }
            .map { $0.name.lowercased() })
    }

    /// Rewrites a name across all historical participants + winners so stats stay unified.
    private func renameAcrossHistory(from old: String, to new: String) {
        for game in games {
            for seat in game.participants where seat.name == old { seat.name = new }
            if game.winnerName == old { game.winnerName = new }
        }
    }
}

// MARK: - Rename sheet

private struct RenamePlayerSheet: View {
    let player: Player
    let takenNames: Set<String>
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text: String

    init(player: Player, takenNames: Set<String>, onSave: @escaping (String) -> Void) {
        self.player = player
        self.takenNames = takenNames
        self.onSave = onSave
        _text = State(initialValue: player.name)
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespaces) }
    private var conflict: Bool { takenNames.contains(trimmed.lowercased()) }
    private var valid: Bool { !trimmed.isEmpty && !conflict }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Rename player")
                .font(.suseExtraBold(18)).foregroundStyle(Palette.cream)
            TextField("", text: $text, prompt: Text("Name").foregroundColor(Palette.sage))
                .font(.suseSemiBold(17)).foregroundStyle(Palette.cream)
                .padding(14)
                .background(Palette.cream.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.cream.opacity(0.16), lineWidth: 1))
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.words)
            if conflict {
                Text("Another player already uses that name.")
                    .font(.suseExtraLight(12.5)).foregroundStyle(Palette.danger)
            } else {
                Text("Updates their name everywhere — past games and the leaderboard too.")
                    .font(.suseExtraLight(12.5)).foregroundStyle(Palette.sage)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Text("Cancel").font(.suseSemiBold(15)).foregroundStyle(Palette.cream)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Palette.cream.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)
                Button {
                    onSave(trimmed); dismiss()
                } label: {
                    Text("Save").font(.suseExtraBold(15)).foregroundStyle(Palette.forest)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Palette.lime, in: RoundedRectangle(cornerRadius: 12))
                        .opacity(valid ? 1 : 0.5)
                }.buttonStyle(.plain).disabled(!valid)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(MolkkyBackground())
    }
}

// MARK: - Merge sheet

private struct MergePlayersSheet: View {
    let players: [Player]
    let onMerge: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var survivor: String

    init(players: [Player], onMerge: @escaping (String) -> Void) {
        self.players = players
        self.onMerge = onMerge
        _survivor = State(initialValue: players.first?.name ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Merge \(players.count) players")
                .font(.suseExtraBold(18)).foregroundStyle(Palette.cream)
            Text("Pick the name to keep. The others fold into it — all their past games and stats combine under one player.")
                .font(.suseExtraLight(13)).foregroundStyle(Palette.sage)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(players, id: \.persistentModelID) { player in
                        Button { survivor = player.name } label: {
                            HStack(spacing: 12) {
                                InitialsBadge(name: player.name, size: 34, tint: player.accentColor)
                                Text(player.name).font(.suseSemiBold(16)).foregroundStyle(Palette.cream)
                                Spacer()
                                Image(systemName: survivor == player.name ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(survivor == player.name ? Palette.lime : Palette.sage)
                            }
                            .padding(12)
                            .background(Palette.pine, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Palette.lime.opacity(survivor == player.name ? 0.5 : 0.14), lineWidth: 1)
                            )
                        }.buttonStyle(.plain)
                    }
                }
            }

            Button {
                onMerge(survivor); dismiss()
            } label: {
                Text("Merge into \(survivor)")
                    .font(.suseExtraBold(16)).foregroundStyle(Palette.forest)
                    .frame(maxWidth: .infinity).padding(.vertical, 15)
                    .background(Palette.lime, in: RoundedRectangle(cornerRadius: 13))
            }.buttonStyle(.plain)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(MolkkyBackground())
    }
}

// MARK: - Player detail

struct PlayerDetailLoader: View {
    @Environment(\.modelContext) private var context
    let playerID: PersistentIdentifier
    @Binding var path: [GameFlow]

    var body: some View {
        if let player = context.model(for: playerID) as? Player {
            PlayerDetailView(player: player, path: $path)
        } else {
            ContentUnavailableView("Player not found", systemImage: "person.slash")
        }
    }
}

struct PlayerDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var player: Player
    @Query(sort: \Player.name) private var players: [Player]
    @Query private var games: [Game]
    @Binding var path: [GameFlow]

    @State private var showRename = false
    @State private var confirmDelete = false

    private var stat: LeaderboardStat? {
        LeaderboardStat.build(players: [player], games: games).first
    }

    private var playerGames: [Game] {
        games.filter { g in g.isComplete && g.participants.contains { $0.name == player.name } }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                accentPicker
                statGrid
                historySection
                actions
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 30)
        }
        .background(MolkkyBackground())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .top) {
            HStack {
                Button { dismiss() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left").font(.system(size: 14, weight: .semibold))
                        Text("Bench").font(.suseSemiBold(14))
                    }
                    .foregroundStyle(Palette.cream)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(Palette.cream.opacity(0.06), in: RoundedRectangle(cornerRadius: 11))
                }.buttonStyle(.plain)
                Spacer()
                Button { player.isPinned.toggle(); try? context.save() } label: {
                    Image(systemName: player.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(player.isPinned ? Palette.forest : Palette.cream)
                        .frame(width: 38, height: 38)
                        .background(player.isPinned ? Palette.lime : Palette.cream.opacity(0.06),
                                    in: RoundedRectangle(cornerRadius: 11))
                }.buttonStyle(.plain)
            }
            .padding(.horizontal, 18).padding(.top, 4).padding(.bottom, 8)
            .background(Palette.forest.opacity(0.9))
        }
        .sheet(isPresented: $showRename) {
            RenamePlayerSheet(player: player, takenNames: otherNames) { newName in
                performRename(to: newName)
            }
            .presentationDetents([.height(230)])
        }
        .confirmationDialog("Remove \(player.name) from the bench?",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Remove \(player.name)", role: .destructive) {
                let target = player
                dismiss()
                DispatchQueue.main.async {
                    context.delete(target)
                    try? context.save()
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Their past games stay on the record — they just leave your pickable bench.")
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            InitialsBadge(name: player.name, size: 72, tint: player.accentColor)
            VStack(alignment: .leading, spacing: 4) {
                Text(player.name.momoTailRoom())
                    .font(.molkkyHeader(40)).foregroundStyle(Palette.cream)
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text(lastPlayedText)
                    .font(.suseExtraLight(13)).foregroundStyle(Palette.sage)
            }
        }
        .padding(.top, 4)
    }

    private var lastPlayedText: String {
        guard let last = player.lastPlayedAt else { return "Hasn't played yet" }
        return "Last played " + last.formatted(.relative(presentation: .named))
    }

    private var accentPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Accent").font(.suseSemiBold(12)).textCase(.uppercase).tracking(1.2)
                .foregroundStyle(Palette.sage)
            HStack(spacing: 12) {
                ForEach(PlayerAccent.options, id: \.self) { opt in
                    let hex = PlayerAccent.hexString(opt)
                    let isOn = player.accentHex?.caseInsensitiveCompare(hex) == .orderedSame
                    Button {
                        player.accentHex = hex
                        try? context.save()
                    } label: {
                        Circle().fill(Color(hex: opt))
                            .frame(width: 30, height: 30)
                            .overlay(Circle().stroke(Palette.cream, lineWidth: isOn ? 3 : 0))
                            .overlay(Circle().stroke(Palette.cream.opacity(0.18), lineWidth: isOn ? 0 : 1))
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private var statGrid: some View {
        let s = stat
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            statTile(s.map { "\($0.gamesPlayed)" } ?? "0", "Games")
            statTile(s.map { "\($0.wins)" } ?? "0", "Wins")
            statTile(s?.winRateLabel ?? "—", "Win %")
            statTile(s?.bestLabel ?? "—", "Best rds")
            statTile(s?.avgLabel ?? "—", "Avg rds")
            statTile(s.map { "\($0.totalStrikes)" } ?? "0", "Strikes")
        }
    }

    private func statTile(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.suseExtraBold(22)).monospacedDigit().foregroundStyle(Palette.cream)
            Text(label).font(.suseSemiBold(10)).textCase(.uppercase).tracking(0.8)
                .foregroundStyle(Palette.sage)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 16)
        .background(Palette.pine, in: RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Palette.lime.opacity(0.12), lineWidth: 1))
    }

    @ViewBuilder private var historySection: some View {
        if !playerGames.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Recent games").font(.suseSemiBold(12)).textCase(.uppercase).tracking(1.2)
                    .foregroundStyle(Palette.sage)
                ForEach(playerGames.prefix(6)) { game in
                    HStack(spacing: 12) {
                        Image(systemName: game.winnerName == player.name ? "trophy.fill" : "flag.checkered")
                            .foregroundStyle(game.winnerName == player.name ? Palette.lime : Palette.sage)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(game.winnerName == player.name ? "Won" : "\(game.winnerName ?? "—") won")
                                .font(.suseSemiBold(15)).foregroundStyle(Palette.cream)
                            Text("\(game.createdAt.formatted(.dateTime.month().day())) · \(game.participants.count) players")
                                .font(.suseExtraLight(12)).foregroundStyle(Palette.sage)
                        }
                        Spacer()
                    }
                    .padding(12)
                    .background(Palette.pine, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Button { path.append(.setup(seedNames: [player.name])) } label: {
                Label("Start a game with \(player.name)", systemImage: "play.fill")
                    .font(.suseExtraBold(15)).foregroundStyle(Palette.forest)
                    .frame(maxWidth: .infinity).padding(.vertical, 15)
                    .background(Palette.lime, in: RoundedRectangle(cornerRadius: 13))
            }.buttonStyle(.plain)

            HStack(spacing: 10) {
                Button { showRename = true } label: {
                    Label("Rename", systemImage: "pencil")
                        .font(.suseSemiBold(15)).foregroundStyle(Palette.cream)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Palette.cream.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)
                Button { confirmDelete = true } label: {
                    Label("Delete", systemImage: "trash")
                        .font(.suseSemiBold(15)).foregroundStyle(Palette.danger)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Palette.danger.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.danger.opacity(0.4), lineWidth: 1))
                }.buttonStyle(.plain)
            }
        }
        .padding(.top, 4)
    }

    private var otherNames: Set<String> {
        Set(players
            .filter { $0.persistentModelID != player.persistentModelID }
            .map { $0.name.lowercased() })
    }

    private func performRename(to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != player.name else { return }
        guard !players.contains(where: {
            $0.persistentModelID != player.persistentModelID &&
            $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame
        }) else { return }
        let old = player.name
        for game in games {
            for seat in game.participants where seat.name == old { seat.name = trimmed }
            if game.winnerName == old { game.winnerName = trimmed }
        }
        player.name = trimmed
        try? context.save()
    }
}
