//
//  BalanceSummary.swift
//  umalog
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation

/// 収支集計の単位。rawValue はセグメントピッカーの表示名。
enum SummaryPeriod: String, CaseIterable {
    /// 日次集計
    case daily = "日"
    /// 月次集計
    case monthly = "月"
    /// 年次集計
    case yearly = "年"
    /// 任意の日付範囲での集計
    case range = "期間"
}

// MARK: - Period Calculator

/// 収支集計の期間計算ロジック。既定では端末のカレンダー（`Calendar.current`）の日境界で計算する。
struct BalanceSummaryPeriodCalc {
    /// 期間計算に使うカレンダー。
    let calendar: Calendar

    /// 期間計算ロジックを構築する。
    /// - Parameter calendar: 期間計算に使うカレンダー。既定値は `Calendar.current`。
    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    /// 指定日を含む集計期間を返す。
    /// - Parameters:
    ///   - period: 集計単位。
    ///   - date: 基準日。
    /// - Returns: 集計期間。期間モード（`.range`）の場合は nil。
    func interval(for period: SummaryPeriod, date: Date) -> DateInterval? {
        switch period {
        case .daily: calendar.dateInterval(of: .day, for: date)
        case .monthly: calendar.dateInterval(of: .month, for: date)
        case .yearly: calendar.dateInterval(of: .year, for: date)
        case .range: nil
        }
    }

    /// 画面で選んだ集計単位と日付から集計期間を返す。期間モードでは開始日・終了日を、それ以外では基準日を使う。
    /// - Parameters:
    ///   - period: 集計単位。
    ///   - date: 日・月・年モードの基準日。
    ///   - from: 期間モードの開始日。
    ///   - to: 期間モードの終了日。
    /// - Returns: 集計期間。期間モードで開始日が終了日より後なら nil。
    func summaryInterval(for period: SummaryPeriod, date: Date, from: Date, to: Date) -> DateInterval? {
        period == .range ? rangeInterval(from: from, to: to) : interval(for: period, date: date)
    }

    /// 開始日から終了日まで（両端の日を含む）の集計期間を半開区間 `[start, end)` として返す。
    /// - Parameters:
    ///   - from: 開始日。
    ///   - to: 終了日。
    /// - Returns: 集計期間。開始日が終了日より後の場合は nil。
    func rangeInterval(from: Date, to: Date) -> DateInterval? {
        let start = calendar.startOfDay(for: from)
        let endDay = calendar.startOfDay(for: to)
        guard start <= endDay,
              let end = calendar.date(byAdding: .day, value: 1, to: endDay)
        else { return nil }
        return DateInterval(start: start, end: end)
    }

    /// 基準日を集計単位で指定ステップ分進めた日付を返す。
    /// - Parameters:
    ///   - date: 基準日。
    ///   - steps: 進めるステップ数。負数で戻す。
    ///   - period: 集計単位。期間モードの場合は日付を変更しない。
    /// - Returns: 移動後の日付。
    func advance(_ date: Date, by steps: Int, unit period: SummaryPeriod) -> Date {
        let component: Calendar.Component
        switch period {
        case .daily: component = .day
        case .monthly: component = .month
        case .yearly: component = .year
        case .range: return date
        }
        return calendar.date(byAdding: component, value: steps, to: date) ?? date
    }

    /// 集計期間のタイトル文字列（例: `2026年6月`）を返す。
    /// - Parameters:
    ///   - period: 集計単位。
    ///   - date: 基準日。
    /// - Returns: タイトル文字列。期間モードの場合は空文字。
    func title(for period: SummaryPeriod, date: Date) -> String {
        let formatter = makeFormatter()
        switch period {
        case .daily: formatter.dateFormat = "yyyy年M月d日"
        case .monthly: formatter.dateFormat = "yyyy年M月"
        case .yearly: formatter.dateFormat = "yyyy年"
        case .range: return ""
        }
        return formatter.string(from: date)
    }

    /// 期間モードのタイトル文字列（例: `2026年6月1日 〜 2026年6月14日 (14日間)`）を返す。
    /// - Parameters:
    ///   - from: 開始日。
    ///   - to: 終了日。
    /// - Returns: タイトル文字列。開始日が終了日より後の場合はエラーメッセージ。
    func rangeTitle(from: Date, to: Date) -> String {
        let start = calendar.startOfDay(for: from)
        let end = calendar.startOfDay(for: to)
        guard start <= end else { return "期間を正しく設定してください" }
        let formatter = makeFormatter()
        formatter.dateFormat = "yyyy年M月d日"
        let fromStr = formatter.string(from: from)
        let toStr = formatter.string(from: to)
        let days = calendar.dateComponents([.day], from: start, to: end).day.map { $0 + 1 } ?? 1
        return "\(fromStr) 〜 \(toStr) (\(days)日間)"
    }

    /// 年ピッカーで選択可能な年の範囲を返す。グレゴリオ暦では 2000〜2050 年を基本とし、他の暦法でも基準日の年を含む範囲を返す。
    /// - Parameter date: 基準日。
    /// - Returns: 選択可能な年の閉区間。
    func yearRange(around date: Date) -> ClosedRange<Int> {
        let current = year(from: date)
        if calendar.identifier == .gregorian {
            return min(2000, current) ... max(2050, current)
        }
        return max(1, current - 20) ... (current + 20)
    }

    /// このカレンダーの暦法とタイムゾーンを設定した日本語フォーマッターを作る。
    /// - Returns: 設定済みの `DateFormatter`。
    private func makeFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "ja_JP")
        return formatter
    }

    /// 日付から年を取り出す。
    /// - Parameter date: 対象の日付。
    /// - Returns: 年。
    func year(from date: Date) -> Int {
        calendar.component(.year, from: date)
    }

    /// 日付から月を取り出す。
    /// - Parameter date: 対象の日付。
    /// - Returns: 月（1〜12）。
    func month(from date: Date) -> Int {
        calendar.component(.month, from: date)
    }

    /// 日付の年だけを変更した日付を返す。変更後の年月に存在しない日は月末日に丸める。
    /// - Parameters:
    ///   - year: 設定する年。
    ///   - date: 基準の日付。
    /// - Returns: 変更後の日付。
    func setYear(_ year: Int, in date: Date) -> Date {
        var comps = calendar.dateComponents([.year, .month, .day], from: date)
        comps.year = year
        return dateClampedToMonthEnd(comps) ?? date
    }

    /// 日付の月だけを変更した日付を返す。変更後の年月に存在しない日は月末日に丸める。
    /// - Parameters:
    ///   - month: 設定する月（1〜12）。
    ///   - date: 基準の日付。
    /// - Returns: 変更後の日付。
    func setMonth(_ month: Int, in date: Date) -> Date {
        var comps = calendar.dateComponents([.year, .month, .day], from: date)
        comps.month = month
        return dateClampedToMonthEnd(comps) ?? date
    }

    /// 日が変更後の年月に存在しない場合（例: 1月31日 → 2月）に月末日へ丸めて Date を生成する。
    /// 丸めないと Calendar が翌月へ繰り上げるため、ピッカーで選んだ月と表示月がズレてしまう。
    /// - Parameter components: year・month・day を含む変更後の日付コンポーネント。
    /// - Returns: 丸め後の日付。生成に失敗した場合は nil。
    private func dateClampedToMonthEnd(_ components: DateComponents) -> Date? {
        var comps = components
        let day = comps.day ?? 1
        comps.day = 1
        guard let firstOfMonth = calendar.date(from: comps),
              let dayRange = calendar.range(of: .day, in: .month, for: firstOfMonth)
        else { return nil }
        comps.day = min(day, dayRange.upperBound - 1)
        return calendar.date(from: comps)
    }
}

// MARK: - Summary

/// 集計期間に開催日が含まれるレースの収支集計。記録を作成した日時ではなく、レースの開催日で期間に振り分ける。
struct BalanceSummary {
    /// 集計対象のレース（集計期間に開催日が含まれるもの）。
    let races: [Race]

    /// レースを集計期間で絞り込んで集計を作る。
    /// - Parameters:
    ///   - races: 絞り込む前の全レース。
    ///   - interval: 集計期間。nil（開始日が終了日より後の期間指定など）なら集計対象を 0 件とする。
    init(races: [Race], in interval: DateInterval?) {
        guard let interval else {
            self.races = []
            return
        }
        // DateInterval.contains は閉区間 [start, end] なので、翌日 0:00 ちょうどのレースが前期間に二重計上されないよう半開区間 [start, end) で判定する
        self.races = races.filter { $0.date >= interval.start && $0.date < interval.end }
    }

    /// 集計対象の購入額合計。
    var totalPurchase: Int {
        races.reduce(0) { $0 + $1.totalPurchase }
    }

    /// 集計対象の払戻額合計。払戻が未入力の馬券は 0 円として数える。
    var totalPayout: Int {
        races.reduce(0) { $0 + $1.totalPayout }
    }

    /// 集計対象の収支（払戻合計 − 購入合計）。
    var balance: Int {
        totalPayout - totalPurchase
    }

    /// 集計対象の回収率（払戻合計 ÷ 購入合計）。購入合計が 0 なら求めない。
    var returnRate: Double? {
        guard totalPurchase > 0 else { return nil }
        return Double(totalPayout) / Double(totalPurchase)
    }

    /// 内訳に並べる順（開催日の新しい順）の集計対象レース。
    var racesByDateDescending: [Race] {
        races.sorted { $0.date > $1.date }
    }
}
