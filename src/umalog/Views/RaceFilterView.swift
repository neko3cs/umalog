//
//  RaceFilterView.swift
//  umalog
//
//  Created by neko3cs on 2026/06/30.
//

import SwiftData
import SwiftUI

// MARK: - RaceFilterView

/// フィルター設定シート。
struct RaceFilterView: View {
    /// 適用するフィルター条件。
    @Binding var filter: RaceFilter
    /// SwiftData から取得した全競馬場。
    @Query(sort: \Venue.sortIndex) private var venues: [Venue]
    /// シートを閉じるためのアクション。
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("区分") {
                    categoryPicker
                }
                Section("グレード") {
                    ForEach(RaceGrade.allCases.filter { $0 != .unspecified }, id: \.self) { grade in
                        gradeToggle(for: grade)
                    }
                }
                Section("日付範囲") {
                    dateRangeRows
                }
                // 競馬場は 49 場あり、先頭に置くと他の条件が画面外に押し出されるため最後に並べる
                ForEach(RaceCategory.allCases, id: \.self) { category in
                    let categoryVenues = venues.filter { $0.category == category.rawValue }
                    if !categoryVenues.isEmpty {
                        Section("競馬場（\(category.shortName)）") {
                            ForEach(categoryVenues) { venue in
                                venueToggle(for: venue)
                            }
                        }
                    }
                }
            }
            .navigationTitle("フィルター")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("クリア") { filter = RaceFilter() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
        }
    }

    /// 指定競馬場の選択行。タップで選択トグルする。
    /// - Parameter venue: 対象の競馬場。
    private func venueToggle(for venue: Venue) -> some View {
        let isSelected = filter.venueIDs.contains(venue.persistentModelID)
        return Button {
            filter.toggleVenue(venue.persistentModelID)
        } label: {
            HStack {
                Text(venue.name)
                    .foregroundStyle(.primary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                }
            }
        }
    }

    /// 区分（中央/地方/海外）選択ピッカー。
    private var categoryPicker: some View {
        Picker("区分", selection: $filter.category) {
            Text("すべて").tag(String?.none)
            ForEach(RaceCategory.allCases, id: \.self) { category in
                Text(category.shortName).tag(String?.some(category.rawValue))
            }
        }
        .pickerStyle(.segmented)
    }

    /// 指定グレードの選択行。タップで選択トグルする。
    /// - Parameter grade: 対象のグレード。
    private func gradeToggle(for grade: RaceGrade) -> some View {
        let isSelected = filter.grades.contains(grade)
        return Button {
            filter.toggleGrade(grade)
        } label: {
            HStack {
                Text(grade.displayName)
                    .foregroundStyle(.primary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                }
            }
        }
    }

    /// 開始日・終了日を設定する行群。
    @ViewBuilder
    private var dateRangeRows: some View {
        dateBoundaryRow(
            label: "開始日を指定",
            isSet: filter.dateFrom != nil,
            onToggle: { on in filter.dateFrom = on ? Calendar.current.startOfDay(for: Date()) : nil },
        )
        if let dateFrom = filter.dateFrom {
            DatePicker(
                "開始日",
                selection: Binding(get: { dateFrom }, set: { filter.dateFrom = $0 }),
                displayedComponents: .date,
            )
        }
        dateBoundaryRow(
            label: "終了日を指定",
            isSet: filter.dateTo != nil,
            onToggle: { on in filter.dateTo = on ? Calendar.current.startOfDay(for: Date()) : nil },
        )
        if let dateTo = filter.dateTo {
            DatePicker(
                "終了日",
                selection: Binding(get: { dateTo }, set: { filter.dateTo = $0 }),
                displayedComponents: .date,
            )
        }
    }

    /// 日付範囲の開始日・終了日指定有無を切り替える行。
    /// - Parameters:
    ///   - label: 行に表示するラベル。
    ///   - isSet: 現在指定済みかどうか。
    ///   - onToggle: 指定有無が切り替わったときに呼ばれるハンドラ。
    private func dateBoundaryRow(label: String, isSet: Bool, onToggle: @escaping (Bool) -> Void) -> some View {
        Button {
            onToggle(!isSet)
        } label: {
            HStack {
                Text(label)
                    .foregroundStyle(.primary)
                Spacer()
                if isSet {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                }
            }
        }
    }
}

// MARK: - FilterChipsView

/// アクティブなフィルター条件をチップ形式で横スクロール表示するビュー。
struct FilterChipsView: View {
    /// 編集対象のフィルター条件。
    @Binding var filter: RaceFilter
    /// 競馬場名のルックアップに使う全競馬場。
    let venues: [Venue]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(filter.venueIDs), id: \.self) { id in
                    if let venue = venues.first(where: { $0.persistentModelID == id }) {
                        FilterChip(label: venue.name) { filter.venueIDs.remove(id) }
                    }
                }
                if let category = filter.category.flatMap(RaceCategory.init(rawValue:)) {
                    FilterChip(label: category.shortName) { filter.category = nil }
                }
                ForEach(RaceGrade.allCases.filter { filter.grades.contains($0) }, id: \.self) { grade in
                    FilterChip(label: grade.displayName) { filter.grades.remove(grade) }
                }
                if let from = filter.dateFrom {
                    FilterChip(label: "\(from.japaneseShortDateString)〜") { filter.dateFrom = nil }
                }
                if let to = filter.dateTo {
                    FilterChip(label: "〜\(to.japaneseShortDateString)") { filter.dateTo = nil }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(Color(.systemBackground))
    }
}

// MARK: - FilterChip

/// 個別フィルター条件を表すチップ。タップで解除できる。
struct FilterChip: View {
    /// チップに表示するラベルテキスト。
    let label: String
    /// タップ時（フィルター解除）に実行するアクション。
    let onRemove: () -> Void

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: 4) {
                Text(label)
                    .font(.caption)
                Image(systemName: "xmark")
                    .font(.caption2)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.accentColor.opacity(0.15))
            .foregroundStyle(Color.accentColor)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
