//
//  RaceListView.swift
//  umalog
//
//  Created by neko3cs on 2026/06/11.
//

import SwiftData
import SwiftUI

/// レース一覧のホーム画面。日付ごとのセクション表示・フィルター・ソート・削除（Undo 対応）を提供する。
struct RaceListView: View {
    /// SwiftData のモデルコンテキスト。
    @Environment(\.modelContext) private var modelContext
    /// ウィンドウの UndoManager。レース削除の取り消しに使う。
    @Environment(\.undoManager) private var undoManager
    /// SwiftData から取得した全レース。
    @Query private var races: [Race]
    /// SwiftData から取得した全競馬場。
    @Query(sort: \Venue.sortIndex) private var venues: [Venue]
    /// レース追加シートの表示状態。
    @State private var showingAddRace = false
    /// レース取り込みシートの表示状態。
    @State private var showingImportRace = false
    /// フィルターシートの表示状態。
    @State private var showingFilter = false
    /// 現在のフィルター条件。
    @State private var filter = RaceFilter()
    /// ソート方向。true なら日付昇順、false なら降順。
    @State private var sortAscending = false

    /// フィルターを適用したレース配列。
    private var filteredRaces: [Race] {
        filter.isActive ? filter.apply(to: races) : races
    }

    /// フィルター適用後のレースを開催日ごとに区切り、ソート方向に従って並べた配列。
    private var daySections: [RaceDaySection] {
        RaceListOrder.sections(of: filteredRaces, ascending: sortAscending)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if filter.isActive {
                    FilterChipsView(filter: $filter, venues: venues)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                List {
                    ForEach(daySections, id: \.date) { section in
                        Section {
                            ForEach(section.races) { race in
                                NavigationLink(destination: RaceDetailView(race: race)) {
                                    RaceRowView(race: race)
                                }
                            }
                            .onDelete { indexSet in
                                for index in indexSet {
                                    RecordDeletion.deleteRace(
                                        section.races[index], in: modelContext, undoManager: undoManager,
                                    )
                                }
                            }
                        } header: {
                            Text(section.date.japaneseShortDateString)
                                .accessibilityIdentifier("race-date-header")
                        }
                    }
                }
                .overlay {
                    if races.isEmpty {
                        ContentUnavailableView(
                            "レースがありません",
                            systemImage: "list.bullet.clipboard",
                            description: Text("右上の + ボタンから、手入力するか AI の予想を取り込んでレースを追加してください"),
                        )
                    } else if filteredRaces.isEmpty {
                        ContentUnavailableView(
                            "条件に一致するレースがありません",
                            systemImage: "line.3.horizontal.decrease.circle",
                            description: Text("フィルター条件を変更してください"),
                        )
                    }
                }
            }
            .animation(.easeInOut(duration: 0.2), value: filter.isActive)
            .navigationTitle("Umalog")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        sortAscending.toggle()
                    } label: {
                        Image(systemName: sortAscending ? "arrow.up" : "arrow.down")
                    }
                    .accessibilityIdentifier("sort-toggle-button")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingFilter = true
                    } label: {
                        Image(
                            systemName: filter.isActive
                                ? "line.3.horizontal.decrease.circle.fill"
                                : "line.3.horizontal.decrease.circle",
                        )
                    }
                    .accessibilityIdentifier("filter-button")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showingAddRace = true
                        } label: {
                            Label("手入力で追加", systemImage: "square.and.pencil")
                        }
                        .accessibilityIdentifier("add-race-manual-button")
                        Button {
                            showingImportRace = true
                        } label: {
                            Label("JSONで取り込み", systemImage: "doc.on.clipboard")
                        }
                        .accessibilityIdentifier("import-race-button")
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityIdentifier("add-race-button")
                }
            }
            .sheet(isPresented: $showingAddRace) {
                RaceFormView()
            }
            .sheet(isPresented: $showingImportRace) {
                RaceJSONImportView()
            }
            .sheet(isPresented: $showingFilter) {
                RaceFilterView(filter: $filter)
            }
        }
    }
}

/// レース一覧の 1 行。レース番号・競馬場・コース情報・収支サマリーを表示する。
struct RaceRowView: View {
    /// 表示対象のレース。
    let race: Race

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("R\(race.raceNumber)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let venue = race.venue {
                    Text(venue.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(race.trackTypeValue.shortName)
                    .font(.caption2)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(race.trackTypeValue == .turf ? Color.green.opacity(0.2) : Color.brown.opacity(0.2))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                Text("\(race.distance)m")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(race.trackCondition)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 4) {
                Text(race.raceName.isEmpty ? "\(race.raceNumber)R" : race.raceName)
                if !race.grade.isEmpty, let gradeEnum = RaceGrade(rawValue: race.grade) {
                    Text(gradeEnum.displayName)
                        .font(.caption2)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(gradeEnum.badgeColor.opacity(0.2))
                        .foregroundStyle(gradeEnum.badgeColor)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
            }
            HStack(spacing: 12) {
                Text("購入 ¥\(race.totalPurchase.formatted())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("払戻 ¥\(race.totalPayout.formatted())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if race.totalPurchase > 0 {
                    Text(race.balance >= 0 ? "+¥\(race.balance.formatted())" : "−¥\((-race.balance).formatted())")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(race.balance >= 0 ? .green : .red)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Grade Badge Color

private extension RaceGrade {
    /// リスト行バッジの背景・前景色。
    var badgeColor: Color {
        switch self {
        case .unspecified: .clear
        case .g1: .purple
        case .g2: .blue
        case .g3: .green
        case .listed: .orange
        case .openSpecial, .general: .secondary
        }
    }
}
