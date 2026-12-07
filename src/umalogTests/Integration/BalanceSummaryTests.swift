//
//  BalanceSummaryTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import SwiftData
import Testing
@testable import umalog

/// 期間ごとの収支集計。レースの開催日で集計期間に振り分け、購入額・払戻額・収支・回収率を合計する。
@MainActor
struct 収支集計Test {
    let container: ModelContainer
    private let calc = BalanceSummaryPeriodCalc()

    init() throws {
        container = try InMemoryStore.makeContainer()
    }

    /// 日本時間の日時を作る。
    /// - Parameters:
    ///   - year: 年。
    ///   - month: 月。
    ///   - day: 日。
    ///   - hour: 時。
    /// - Returns: 日時。
    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calc.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? Date()
    }

    /// 馬券を 1 枚持つレースを保存する。
    /// - Parameters:
    ///   - date: 開催日。
    ///   - purchase: 購入額。
    ///   - payout: 払戻額（0 は未入力）。
    /// - Returns: 保存したレース。
    @discardableResult
    private func race(on date: Date, purchase: Int, payout: Int) -> Race {
        let ctx = container.mainContext
        let race = Race(date: date); ctx.insert(race)
        let bet = Bet(race: race, payoutAmount: payout); ctx.insert(bet)
        if purchase > 0 {
            ctx.insert(BetSelection(bet: bet, selection: "1", unitPrice: purchase, combinationCount: 1))
        }
        return race
    }

    /// 保存されている全レース。
    private var allRaces: [Race] {
        get throws { try container.mainContext.fetch(FetchDescriptor<Race>()) }
    }

    @Test func 開催日が集計期間に含まれるレースだけを合計する() throws {
        race(on: date(2026, 5, 31), purchase: 9000, payout: 0)
        race(on: date(2026, 6, 1), purchase: 1000, payout: 3000)
        race(on: date(2026, 6, 30), purchase: 2000, payout: 0)
        race(on: date(2026, 7, 1), purchase: 9000, payout: 9000)

        let summary = try BalanceSummary(races: allRaces, in: calc.interval(for: .monthly, date: date(2026, 6, 15)))

        #expect(summary.races.count == 2)
        #expect(summary.totalPurchase == 3000)
        #expect(summary.totalPayout == 3000) // 払戻未入力の馬券は 0 円
        #expect(summary.balance == 0)
        #expect(summary.returnRate == 1.0)
    }

    @Test func 記録を入力した年ではなく開催日の年に集計する() throws {
        // 2026 年に入力した、2025 年の開催日のレース
        race(on: date(2025, 12, 28), purchase: 1000, payout: 1500)

        let inputYear = try BalanceSummary(races: allRaces, in: calc.interval(for: .yearly, date: date(2026, 1, 5)))
        let raceYear = try BalanceSummary(races: allRaces, in: calc.interval(for: .yearly, date: date(2025, 1, 1)))

        #expect(inputYear.races.isEmpty)
        #expect(raceYear.balance == 500)
    }

    @Test func 期間指定では開始日と終了日の両端の日を含む() throws {
        race(on: date(2026, 6, 1, hour: 0), purchase: 100, payout: 0)
        race(on: date(2026, 6, 14, hour: 23), purchase: 200, payout: 0)
        race(on: date(2026, 6, 15), purchase: 400, payout: 0)

        let interval = calc.summaryInterval(
            for: .range, date: date(2000, 1, 1), from: date(2026, 6, 1, hour: 18), to: date(2026, 6, 14, hour: 6),
        )
        let summary = try BalanceSummary(races: allRaces, in: interval)

        #expect(summary.totalPurchase == 300)
    }

    @Test func `期間指定の開始日が終了日より後なら集計対象を 0 件とする`() throws {
        race(on: date(2026, 6, 10), purchase: 1000, payout: 0)

        let interval = calc.summaryInterval(for: .range, date: date(2026, 6, 10), from: date(2026, 6, 11), to: date(2026, 6, 9))
        let summary = try BalanceSummary(races: allRaces, in: interval)

        #expect(interval == nil)
        #expect(summary.races.isEmpty)
        #expect(summary.totalPurchase == 0)
        #expect(summary.returnRate == nil)
    }

    @Test func `購入額の合計が 0 なら回収率を求めない`() throws {
        race(on: date(2026, 6, 10), purchase: 0, payout: 0)

        let summary = try BalanceSummary(races: allRaces, in: calc.interval(for: .daily, date: date(2026, 6, 10)))

        #expect(summary.races.count == 1)
        #expect(summary.returnRate == nil)
    }

    @Test func 日月年の集計では期間指定の開始日と終了日を使わない() {
        let interval = calc.summaryInterval(for: .daily, date: date(2026, 6, 10), from: date(2020, 1, 1), to: date(2030, 1, 1))
        #expect(interval == calc.interval(for: .daily, date: date(2026, 6, 10)))
    }

    @Test func 内訳は開催日の新しい順に並ぶ() throws {
        let older = race(on: date(2026, 6, 2), purchase: 100, payout: 0)
        let newer = race(on: date(2026, 6, 20), purchase: 100, payout: 0)
        let middle = race(on: date(2026, 6, 10), purchase: 100, payout: 0)

        let summary = try BalanceSummary(races: allRaces, in: calc.interval(for: .monthly, date: date(2026, 6, 1)))

        #expect(summary.racesByDateDescending.map(ObjectIdentifier.init) == [newer, middle, older].map(ObjectIdentifier.init))
    }

    @Test func `翌日 0 時ちょうどの開催日を持つレースは前日や前月や前年や前期間に含まれない`() throws {
        // 日付のみで生成されたレコード（00:00:00 ちょうど）を模擬
        race(on: date(2026, 6, 1, hour: 0), purchase: 1000, payout: 2000)
        race(on: date(2026, 7, 1, hour: 0), purchase: 2000, payout: 0)
        race(on: date(2027, 1, 1, hour: 0), purchase: 3000, payout: 0)

        let may31 = try BalanceSummary(races: allRaces, in: calc.interval(for: .daily, date: date(2026, 5, 31)))
        let jun01 = try BalanceSummary(races: allRaces, in: calc.interval(for: .daily, date: date(2026, 6, 1)))
        let june = try BalanceSummary(races: allRaces, in: calc.interval(for: .monthly, date: date(2026, 6, 15)))
        let year2026 = try BalanceSummary(races: allRaces, in: calc.interval(for: .yearly, date: date(2026, 6, 15)))
        let range = try BalanceSummary(
            races: allRaces,
            in: calc.rangeInterval(from: date(2026, 6, 1), to: date(2026, 6, 30)),
        )

        #expect(may31.races.isEmpty)
        #expect(jun01.races.count == 1)
        #expect(jun01.totalPurchase == 1000)
        #expect(june.races.count == 1)
        #expect(june.totalPurchase == 1000)
        #expect(year2026.races.count == 2)
        #expect(year2026.totalPurchase == 3000)
        #expect(range.races.count == 1)
        #expect(range.totalPurchase == 1000)
    }

    @Test func 異なるタイムゾーンの日境界で集計期間に振り分けられる() throws {
        var london = Calendar(identifier: .gregorian)
        london.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        let londonCalc = BalanceSummaryPeriodCalc(calendar: london)
        let londonDate = try #require(london.date(from: DateComponents(year: 2026, month: 10, day: 31, hour: 17)))
        race(on: londonDate, purchase: 500, payout: 1000)

        let oct31 = try BalanceSummary(
            races: allRaces,
            in: londonCalc.interval(for: .daily, date: #require(london.date(from: DateComponents(year: 2026, month: 10, day: 31, hour: 12)))),
        )
        let nov01 = try BalanceSummary(
            races: allRaces,
            in: londonCalc.interval(for: .daily, date: #require(london.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12)))),
        )

        #expect(oct31.totalPurchase == 500)
        #expect(nov01.races.isEmpty)
    }
}
