import SwiftUI

struct ProgressDashboardView: View {
    @EnvironmentObject private var appState: AppState

    private let families: [(String, String, OpeningFamily)] = [
        ("01.", "E4",    .e4),
        ("02.", "D4",    .d4),
        ("03.", "FLANK", .flank)
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button { appState.navigationPath.removeLast() } label: {
                    HStack(spacing: 4) {
                        Text("←").font(.mono(9)).foregroundStyle(DS.secondary)
                        Text("OPENINGS").font(.mono(9)).foregroundStyle(DS.secondary)
                    }
                }
                .buttonStyle(.plain)
                Spacer()
                Text("PROGRESS").font(.mono(9)).foregroundStyle(DS.secondary)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 16)

            DSBorder()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Summary stats row
                    summaryRow
                        .padding(.horizontal, 32)
                        .padding(.vertical, 28)

                    DSBorder()

                    // Due for review
                    if !appState.dueForReview.isEmpty {
                        dueForReviewSection
                        DSBorder()
                    }

                    // Per-family breakdown
                    ForEach(families, id: \.2) { num, label, family in
                        familySection(num: num, label: label, family: family)
                    }

                    Spacer(minLength: 48)
                }
            }
            .scrollIndicators(.hidden)
        }
        .background(Color.black)
        .toolbar(.hidden)
    }

    // MARK: Summary Row

    private var summaryRow: some View {
        HStack(spacing: 0) {
            StatCell(value: "\(appState.totalMovesMastered)", label: "MOVES MASTERED")
            DSBorder(axis: .vertical).frame(height: 40)
            StatCell(value: "\(appState.openingsMastered)", label: "OPENINGS MASTERED")
            DSBorder(axis: .vertical).frame(height: 40)
            StatCell(value: "\(appState.dueForReview.count)", label: "DUE FOR REVIEW")
            DSBorder(axis: .vertical).frame(height: 40)
            StatCell(value: "\(appState.openings.count)", label: "TOTAL OPENINGS")
        }
    }

    // MARK: Due for Review

    private var dueForReviewSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text("00.")
                    .font(.mono(9))
                    .foregroundStyle(DS.secondary)
                Text("DUE FOR REVIEW")
                    .font(.mono(9))
                    .foregroundStyle(DS.secondary)
            }
            .padding(.horizontal, 32)
            .padding(.top, 24)
            .padding(.bottom, 12)

            ForEach(appState.dueForReview) { opening in
                let p = appState.progressFor(opening)
                HStack(spacing: 0) {
                    Button {
                        appState.navigationPath.append(AppRoute.learn(opening))
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(opening.name)
                                .font(.display(13))
                                .foregroundStyle(DS.dim)
                            if !opening.variation.isEmpty {
                                Text(opening.variation)
                                    .font(.system(size: 10))
                                    .foregroundStyle(DS.secondary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    if let last = p.lastStudied {
                        Text(relativeDate(last))
                            .font(.mono(9))
                            .foregroundStyle(DS.secondary)
                            .padding(.trailing, 16)
                    }
                    Button {
                        appState.navigationPath.append(AppRoute.quiz(opening))
                    } label: {
                        Text("QUIZ NOW")
                            .font(.mono(9))
                            .foregroundStyle(DS.gold)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 10)

                DSBorder()
            }
        }
        .padding(.bottom, 12)
    }

    // MARK: Family Section

    @ViewBuilder
    private func familySection(num: String, label: String, family: OpeningFamily) -> some View {
        let openings = appState.openingsForFamily(family)
        if !openings.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(num).font(.mono(9)).foregroundStyle(DS.secondary)
                    Text(label).font(.mono(9)).foregroundStyle(DS.secondary)
                }
                .padding(.horizontal, 32)
                .padding(.top, 24)
                .padding(.bottom, 12)

                ForEach(openings) { opening in
                    let p = appState.progressFor(opening)
                    progressRow(opening: opening, progress: p)
                    DSBorder()
                }
            }
            .padding(.bottom, 12)
        }
    }

    private func progressRow(opening: Opening, progress: OpeningProgress) -> some View {
        Button {
            appState.navigationPath.append(AppRoute.learn(opening))
        } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(opening.name)
                        .font(.display(13))
                        .foregroundStyle(DS.dim)
                    if !opening.variation.isEmpty {
                        Text(opening.variation)
                            .font(.system(size: 10))
                            .foregroundStyle(DS.secondary)
                    }
                }
                .frame(width: 200, alignment: .leading)

                Spacer()

                // Thin gold progress bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(DS.dim)
                            .frame(height: 1)
                        Rectangle()
                            .fill(DS.gold)
                            .frame(width: geo.size.width * progress.masteryPercent / 100.0, height: 1)
                    }
                    .frame(height: 1)
                    .frame(maxHeight: .infinity, alignment: .center)
                }
                .frame(height: 20)

                // Percent
                Text(String(format: "%.0f%%", progress.masteryPercent))
                    .font(.mono(9))
                    .foregroundStyle(DS.secondary)
                    .frame(width: 36, alignment: .trailing)

                // Stars
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { i in
                        Text("★")
                            .font(.system(size: 9))
                            .foregroundStyle(i < progress.starRating ? DS.gold : DS.dim)
                    }
                }
                .frame(width: 36, alignment: .trailing)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Helpers

    private func relativeDate(_ date: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: date, to: Date()).day ?? 0
        if days == 0 { return "TODAY" }
        if days == 1 { return "YESTERDAY" }
        return "\(days)D AGO"
    }
}

// MARK: — Stat Cell

private struct StatCell: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.display(22, weight: .light))
                .foregroundStyle(Color.white)
            Text(label)
                .font(.mono(8))
                .foregroundStyle(DS.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}
