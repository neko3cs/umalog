//
//  BalanceSummaryView.swift
//  umalog
//
//  Created by neko3cs on 2026/06/11.
//

import SwiftData
import SwiftUI

// MARK: - BalanceSummaryView

/// 収支サマリー画面。日・月・年・期間の単位で購入合計・払戻合計・収支・回収率を集計表示する。
struct BalanceSummaryView: View {
    /// SwiftData から取得した全レース。
    @Query private var races: [Race]

    /// 選択中の集計単位。
    @State private var period: SummaryPeriod = .monthly
    /// 日・月・年モードの基準日。
    @State private var selectedDate: Date = .init()
    /// 期間モードの開始日。初期値は 1 か月前。
    @State private var fromDate: Date = Calendar.current.date(
        byAdding: .month, value: -1, to: Date(),
    ) ?? Date()
    /// 期間モードの終了日。
    @State private var toDate: Date = .init()

    /// 期間計算ロジック。端末のカレンダー（タイムゾーン含む）の変更にも追従する。
    private var calc: BalanceSummaryPeriodCalc {
        BalanceSummaryPeriodCalc(calendar: .autoupdatingCurrent)
    }

    /// 現在の集計期間に開催日が含まれるレースの集計。
    private var summary: BalanceSummary {
        BalanceSummary(
            races: races,
            in: calc.summaryInterval(for: period, date: selectedDate, from: fromDate, to: toDate),
        )
    }

    var body: some View {
        NavigationStack {
            List {
                periodControlSection
                summarySection(summary)
                if !summary.races.isEmpty {
                    breakdownSection(summary)
                }
            }
            .navigationTitle("収支")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("今日") {
                        goToToday()
                    }
                    .accessibilityIdentifier("today-button")
                }
            }
        }
    }

    /// 日/月/年モードでは選択日を、期間モードでは開始日・終了日を今日にリセットする
    private func goToToday() {
        let today = Date()
        selectedDate = today
        fromDate = today
        toDate = today
    }

    // MARK: - Period Control Section

    /// 集計単位ピッカー・前後移動・日付選択をまとめたセクション。
    private var periodControlSection: some View {
        Section {
            Picker("集計単位", selection: $period) {
                ForEach(SummaryPeriod.allCases, id: \.self) {
                    Text($0.rawValue).tag($0)
                }
            }
            .pickerStyle(.segmented)

            navigationRow
            periodPickerRow
        }
    }

    /// 期間タイトルと前後移動ボタンの行。期間モードでは移動ボタンを無効化する。
    private var navigationRow: some View {
        HStack {
            Button {
                selectedDate = calc.advance(selectedDate, by: -1, unit: period)
            } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 32)
            }
            .buttonStyle(.borderless)
            .disabled(period == .range)
            .accessibilityIdentifier("period-prev-button")
            Spacer()
            Group {
                if period == .range {
                    Text(calc.rangeTitle(from: fromDate, to: toDate))
                        .multilineTextAlignment(.center)
                } else {
                    Text(calc.title(for: period, date: selectedDate))
                }
            }
            .font(.headline)
            .accessibilityIdentifier("period-title")
            Spacer()
            Button {
                selectedDate = calc.advance(selectedDate, by: 1, unit: period)
            } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 32)
            }
            .buttonStyle(.borderless)
            .disabled(period == .range)
            .accessibilityIdentifier("period-next-button")
        }
    }

    /// 集計単位に応じた日付選択 UI（日: DatePicker / 月: 年月ピッカー / 年: 年ピッカー / 期間: 範囲指定）。
    @ViewBuilder
    private var periodPickerRow: some View {
        switch period {
        case .daily:
            DatePicker("日付", selection: $selectedDate, displayedComponents: .date)
                .environment(\.locale, Locale(identifier: "ja_JP"))
        case .monthly:
            HStack {
                Picker("年", selection: Binding(
                    get: { calc.year(from: selectedDate) },
                    set: { selectedDate = calc.setYear($0, in: selectedDate) },
                )) {
                    ForEach(calc.yearRange(around: selectedDate), id: \.self) { year in
                        Text(verbatim: "\(year)年").tag(year)
                    }
                }
                .frame(maxWidth: .infinity)
                Picker("月", selection: Binding(
                    get: { calc.month(from: selectedDate) },
                    set: { selectedDate = calc.setMonth($0, in: selectedDate) },
                )) {
                    ForEach(1 ... 12, id: \.self) { month in
                        Text(verbatim: "\(month)月").tag(month)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        case .yearly:
            Picker("年", selection: Binding(
                get: { calc.year(from: selectedDate) },
                set: { selectedDate = calc.setYear($0, in: selectedDate) },
            )) {
                ForEach(calc.yearRange(around: selectedDate), id: \.self) { year in
                    Text(verbatim: "\(year)年").tag(year)
                }
            }
            .frame(maxWidth: .infinity)
        case .range:
            rangePickers
        }
    }

    /// 期間モードの開始日・終了日ピッカーと順序エラーの表示。
    private var rangePickers: some View {
        VStack(spacing: 0) {
            DatePicker("開始日", selection: $fromDate, displayedComponents: .date)
                .environment(\.locale, Locale(identifier: "ja_JP"))
            DatePicker("終了日", selection: $toDate, displayedComponents: .date)
                .environment(\.locale, Locale(identifier: "ja_JP"))
            if calc.rangeInterval(from: fromDate, to: toDate) == nil {
                Text("開始日は終了日より前に設定してください")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.top, 4)
            }
        }
    }

    // MARK: - Summary Section

    /// 購入合計・払戻合計・収支・回収率・レース数の集計セクション。
    /// - Parameter summary: 表示する集計。
    /// - Returns: 集計セクションのビュー。
    private func summarySection(_ summary: BalanceSummary) -> some View {
        let balance = summary.balance
        return Section("集計") {
            summaryRow("購入合計", "¥\(summary.totalPurchase.formatted())")
            summaryRow("払戻合計", "¥\(summary.totalPayout.formatted())")
            summaryRow(
                "収支",
                "\(balance >= 0 ? "+" : "−")¥\(abs(balance).formatted())",
                color: summary.totalPurchase == 0 ? .primary : balance >= 0 ? .green : .red,
            )
            if let rate = summary.returnRate {
                summaryRow("回収率", String(format: "%.1f%%", rate * 100))
            }
            summaryRow("レース数", "\(summary.races.count) R")
        }
    }

    // MARK: - Breakdown Section

    /// 集計期間内のレースを日付降順で並べた内訳セクション。
    /// - Parameter summary: 内訳を表示する集計。
    /// - Returns: 内訳セクションのビュー。
    private func breakdownSection(_ summary: BalanceSummary) -> some View {
        Section("内訳") {
            ForEach(summary.racesByDateDescending) { race in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(race.date.japaneseShortDateString)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if let venue = race.venue {
                                Text(venue.name)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Text("R\(race.raceNumber)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text(race.raceName.isEmpty ? "R\(race.raceNumber)" : race.raceName)
                            .font(.body)
                    }
                    Spacer()
                    if race.totalPurchase > 0 {
                        Text("\(race.balance >= 0 ? "+" : "−")¥\(abs(race.balance).formatted())")
                            .font(.callout)
                            .fontWeight(.medium)
                            .foregroundStyle(race.balance >= 0 ? .green : .red)
                    }
                }
            }
        }
    }

    /// 集計セクションのラベルと値の行を生成する。
    /// - Parameters:
    ///   - label: 行ラベル。
    ///   - value: 表示する値。
    ///   - color: 値の文字色。
    /// - Returns: 集計行のビュー。
    private func summaryRow(_ label: String, _ value: String, color: Color = .primary) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .foregroundStyle(color)
                .fontWeight(.medium)
        }
    }
}
