import SwiftUI
import AppKit

// MARK: — Design System

enum DS {
    static let gold      = Color(red: 200/255, green: 169/255, blue: 110/255) // #C8A96E
    static let secondary = Color(white: 85/255)                                // #555555
    static let border    = Color.white.opacity(0.08)
    static let dim       = Color(white: 51/255)                                // #333333
    static let bodyText  = Color(white: 136/255)                               // #888888

    static let lightSquare = Color(red: 26/255,  green: 26/255,  blue: 26/255)  // #1A1A1A
    static let darkSquare  = Color(red: 13/255,  green: 13/255,  blue: 13/255)  // #0D0D0D
    static let whitePiece  = Color(red: 232/255, green: 224/255, blue: 204/255) // #E8E0CC
    static let blackPiece  = Color(red: 42/255,  green: 42/255,  blue: 42/255)  // #2A2A2A
}

extension Font {
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
    static func display(_ size: CGFloat, weight: Font.Weight = .light) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

// MARK: — Shared Components

struct DSBorder: View {
    var axis: Axis = .horizontal
    var body: some View {
        if axis == .horizontal {
            Rectangle().fill(DS.border).frame(height: 1)
        } else {
            Rectangle().fill(DS.border).frame(width: 1)
        }
    }
}

struct ThinMasteryRing: View {
    let percent: Double
    var body: some View {
        ZStack {
            Circle().stroke(DS.dim, lineWidth: 1)
            Circle()
                .trim(from: 0, to: min(percent / 100.0, 1.0))
                .stroke(DS.gold, style: StrokeStyle(lineWidth: 1, lineCap: .butt))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 16, height: 16)
    }
}

// MARK: — Flip Button

struct FlipButton: View {
    @Binding var isOn: Bool
    var body: some View {
        Button { isOn.toggle() } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 11))
                .foregroundStyle(isOn ? DS.gold : DS.secondary)
        }
        .buttonStyle(.plain)
        .help("Flip board")
    }
}

// MARK: — Window Configurator

struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.backgroundColor = .black
            window.isMovableByWindowBackground = true
        }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: — HomeView

struct HomeView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedOpening: Opening? = nil
    @State private var searchText: String = ""
    @State private var expanded: Set<String> = []

    /// Name-grouped openings, filtered by the search field.
    private var filteredGroups: [(name: String, items: [Opening])] {
        let q = searchText.trimmingCharacters(in: .whitespaces)
        return appState.groupedOpenings.compactMap { group in
            if q.isEmpty { return group }
            if group.name.localizedCaseInsensitiveContains(q) { return group }
            let items = group.items.filter {
                $0.variation.localizedCaseInsensitiveContains(q) ||
                $0.eco.localizedCaseInsensitiveContains(q)
            }
            return items.isEmpty ? nil : (name: group.name, items: items)
        }
    }

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                leftPanel
                    .frame(width: geo.size.width * 0.28)
                DSBorder(axis: .vertical)
                rightPanel
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color.black)
        .toolbar(.hidden)
        .onAppear {
            if selectedOpening == nil { selectedOpening = appState.openings.first }
        }
    }

    // MARK: Left Panel

    private var leftPanel: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("OPENINGS")
                    .font(.system(size: 11, weight: .regular))
                    .tracking(4)
                    .foregroundStyle(DS.secondary)
                Spacer()
                Button {
                    appState.navigationPath.append(AppRoute.universalQuiz)
                } label: {
                    Text("QUIZ ALL")
                        .font(.mono(9))
                        .foregroundStyle(DS.gold)
                }
                .buttonStyle(.plain)
                Button {
                    appState.navigationPath.append(AppRoute.progress)
                } label: {
                    Text("PROGRESS")
                        .font(.mono(9))
                        .foregroundStyle(DS.secondary)
                }
                .buttonStyle(.plain)
                .padding(.leading, 14)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)

            DSBorder()

            // Search
            ZStack(alignment: .leading) {
                if searchText.isEmpty {
                    Text("SEARCH")
                        .font(.mono(10))
                        .foregroundStyle(DS.secondary)
                        .allowsHitTesting(false)
                }
                HStack {
                    TextField("", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.mono(10))
                        .foregroundStyle(Color.white)
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Text("×").font(.mono(14)).foregroundStyle(DS.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .overlay(DSBorder(), alignment: .bottom)

            // Opening list — grouped by name, variations nested
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(filteredGroups, id: \.name) { group in
                        groupRows(group)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .background(Color.black)
    }

    // MARK: Grouped Rows

    private func isExpanded(_ name: String) -> Bool {
        !searchText.trimmingCharacters(in: .whitespaces).isEmpty || expanded.contains(name)
    }

    @ViewBuilder
    private func groupRows(_ group: (name: String, items: [Opening])) -> some View {
        if group.items.count == 1 {
            // Single variation — select directly
            variationRow(opening: group.items[0], showName: true)
            Divider().background(Color(white: 0.1))
        } else {
            // Group header
            Button {
                if expanded.contains(group.name) { expanded.remove(group.name) }
                else { expanded.insert(group.name) }
            } label: {
                HStack(spacing: 8) {
                    Text(isExpanded(group.name) ? "▾" : "▸")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(Color(white: 0.4))
                        .frame(width: 10)
                    Text(group.name)
                        .font(.system(size: 13))
                        .foregroundColor(group.items.contains(where: { $0.id == selectedOpening?.id }) ? .white : Color(white: 0.6))
                    Spacer()
                    Text("\(group.items.count)")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(Color(white: 0.3))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider().background(Color(white: 0.1))

            if isExpanded(group.name) {
                ForEach(group.items) { opening in
                    variationRow(opening: opening, showName: false)
                        .padding(.leading, 18)
                    Divider().background(Color(white: 0.07))
                }
            }
        }
    }

    private func variationRow(opening: Opening, showName: Bool) -> some View {
        Button(action: { selectedOpening = opening }) {
            VStack(alignment: .leading, spacing: 4) {
                if showName {
                    Text(opening.name)
                        .font(.system(size: 13))
                        .foregroundColor(selectedOpening?.id == opening.id ? .white : Color(white: 0.6))
                }
                Text(opening.variation.isEmpty ? "Main Line" : opening.variation)
                    .font(.system(size: showName ? 10 : 12, design: .monospaced))
                    .foregroundColor(selectedOpening?.id == opening.id ? Color(white: 0.85) : Color(white: showName ? 0.35 : 0.5))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Right Panel

    @ViewBuilder
    private var rightPanel: some View {
        if let opening = selectedOpening {
            OpeningDetailPanel(opening: opening)
        } else {
            VStack {
                Text("SELECT AN OPENING")
                    .font(.mono(10))
                    .foregroundStyle(DS.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
        }
    }

}

// MARK: — Opening Row

struct OpeningRow: View {
    let opening: Opening
    let progress: OpeningProgress
    let isSelected: Bool
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(isSelected ? Color.white : Color.clear)
                .frame(width: 2)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(opening.name)
                        .font(.display(13))
                        .foregroundStyle(isSelected ? Color.white : DS.dim)
                        .lineLimit(1)

                    if !opening.variation.isEmpty {
                        Text(opening.variation)
                            .font(.system(size: 10))
                            .foregroundStyle(DS.secondary)
                            .lineLimit(1)
                    }

                    HStack(spacing: 8) {
                        Text(opening.eco)
                            .font(.mono(9))
                            .foregroundStyle(DS.gold)
                        Text("●")
                            .font(.system(size: 7))
                            .foregroundStyle(difficultyColor)
                    }
                }
                Spacer()
                ThinMasteryRing(percent: progress.masteryPercent)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .opacity(isHovered && !isSelected ? 0.6 : 1.0)
        .background(isSelected ? Color.white.opacity(0.03) : Color.clear)
        .onHover { isHovered = $0 }
        .animation(.linear(duration: 0.15), value: isHovered)
    }

    private var difficultyColor: Color {
        switch opening.difficulty {
        case .beginner:     DS.gold
        case .intermediate: Color.white
        case .advanced:     DS.secondary
        }
    }
}

// MARK: — Opening Detail Panel

struct OpeningDetailPanel: View {
    let opening: Opening
    @EnvironmentObject private var appState: AppState
    @State private var hoveredMode: String? = nil

    private let modes = ["LEARN", "PRACTICE", "QUIZ"]

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Name + variation
                    VStack(alignment: .leading, spacing: 6) {
                        Text(opening.name)
                            .font(.display(28, weight: .light))
                            .foregroundStyle(Color.white)

                        if !opening.variation.isEmpty {
                            Text(opening.variation)
                                .font(.system(size: 13))
                                .foregroundStyle(DS.secondary)
                        }

                        HStack(spacing: 12) {
                            Text(opening.eco)
                                .font(.mono(9))
                                .foregroundStyle(DS.gold)
                            Text("●")
                                .font(.system(size: 7))
                                .foregroundStyle(difficultyColor)
                            Text(opening.difficulty.displayName.uppercased())
                                .font(.mono(9))
                                .foregroundStyle(DS.secondary)
                            Text(opening.colour.uppercased())
                                .font(.mono(9))
                                .foregroundStyle(DS.secondary)
                        }
                        .padding(.top, 4)
                    }
                    .frame(maxWidth: geo.size.width * 0.65, alignment: .leading)
                    .padding(.horizontal, 48)
                    .padding(.top, 48)
                    .padding(.bottom, 32)

                    DSBorder()

                    // Mode buttons
                    HStack(spacing: 0) {
                        ForEach(Array(modes.enumerated()), id: \.element) { idx, mode in
                            Button { navigate(to: mode) } label: {
                                VStack(spacing: 0) {
                                    Rectangle()
                                        .fill(hoveredMode == mode ? DS.gold : Color.clear)
                                        .frame(height: 1)
                                    Text(mode)
                                        .font(.mono(10))
                                        .foregroundStyle(hoveredMode == mode ? Color.white : DS.dim)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 16)
                                }
                            }
                            .buttonStyle(.plain)
                            .onHover { hovering in hoveredMode = hovering ? mode : nil }

                            if idx < modes.count - 1 {
                                DSBorder(axis: .vertical).frame(height: 49)
                            }
                        }
                    }
                    .animation(.linear(duration: 0.15), value: hoveredMode)

                    DSBorder()

                    // FCO briefing + themes
                    VStack(alignment: .leading, spacing: 14) {
                        Text(opening.fcoBriefing)
                            .font(.system(size: 12))
                            .foregroundStyle(DS.bodyText)
                            .lineSpacing(8)
                            .frame(maxWidth: geo.size.width * 0.65, alignment: .leading)

                        if !opening.strategicThemes.isEmpty {
                            Text(opening.strategicThemes.joined(separator: ", "))
                                .font(.system(size: 10))
                                .foregroundStyle(DS.secondary)
                                .frame(maxWidth: geo.size.width * 0.65, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 48)
                    .padding(.vertical, 32)

                    Spacer(minLength: 48)
                }
            }
            .scrollIndicators(.hidden)
        }
        .background(Color.black)
    }

    private func navigate(to mode: String) {
        switch mode {
        case "LEARN":    appState.navigationPath.append(AppRoute.learn(opening))
        case "PRACTICE": appState.navigationPath.append(AppRoute.practice(opening))
        case "QUIZ":     appState.navigationPath.append(AppRoute.quiz(opening))
        default: break
        }
    }

    private var difficultyColor: Color {
        switch opening.difficulty {
        case .beginner:     DS.gold
        case .intermediate: Color.white
        case .advanced:     DS.secondary
        }
    }
}
