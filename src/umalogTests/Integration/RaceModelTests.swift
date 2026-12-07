//
//  RaceModelTests.swift
//  umalog
//
//  Created by neko3cs on 2026/06/12.
//

import Foundation
import SwiftData
import Testing
@testable import umalog

/// レース単位の購入額・払戻額・収支・回収率と着順、レースと馬券の関連。
@MainActor
struct レースモデルTest {
    let container: ModelContainer

    init() throws {
        let schema = Schema([Race.self, Bet.self, BetSelection.self, RaceEntry.self, Venue.self, TicketType.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
    }

    /// 購入額と払戻額の組から馬券を作り、レースに付ける。
    /// - Parameter amounts: 馬券ごとの購入額と払戻額。
    /// - Returns: 馬券を付けたレース。
    private func race(bets amounts: [(purchase: Int, payout: Int)]) -> Race {
        let ctx = container.mainContext
        let race = Race(); ctx.insert(race)
        race.bets = amounts.map { amount in
            let bet = Bet(race: race, payoutAmount: amount.payout)
            ctx.insert(bet)
            if amount.purchase > 0 {
                ctx.insert(BetSelection(bet: bet, selection: "1", unitPrice: amount.purchase, combinationCount: 1))
            }
            return bet
        }
        return race
    }

    // MARK: - 馬券がないレース

    @Test(arguments: [nil, []] as [[Bet]?])
    func `馬券がないレースは購入も払戻も収支も 0 円で回収率を求めない`(bets: [Bet]?) {
        let race = Race(); container.mainContext.insert(race)
        race.bets = bets
        #expect(race.totalPurchase == 0)
        #expect(race.totalPayout == 0)
        #expect(race.balance == 0)
        #expect(race.returnRate == nil)
    }

    // MARK: - 合計と収支

    @Test(arguments: [
        ([(1000, 0)], (1000, 0)), // 払戻未入力の馬券は払戻 0 円
        ([(1000, 3000)], (1000, 3000)),
        ([(1000, 2500), (500, 0)], (1500, 2500)), // 一部だけ払戻を入力
        ([(1000, 2000), (500, 800), (200, 0)], (1700, 2800)),
    ] as [([(Int, Int)], (Int, Int))])
    func レースの購入額と払戻額は馬券の合計で収支は払戻合計から購入合計を引いた値になる(
        bets: [(Int, Int)], totals: (purchase: Int, payout: Int),
    ) {
        let race = race(bets: bets.map { (purchase: $0.0, payout: $0.1) })
        #expect(race.totalPurchase == totals.purchase)
        #expect(race.totalPayout == totals.payout)
        #expect(race.balance == totals.payout - totals.purchase)
    }

    // MARK: - 回収率

    @Test(arguments: [
        ([(1000, 2000)], 2.0 as Double?),
        ([(1000, 400)], 0.4),
        ([(1000, 1000)], 1.0),
        ([(500, 0), (500, 1500)], 1.5),
        ([(0, 0)], nil), // 購入額の合計が 0 なら求めない
    ] as [([(Int, Int)], Double?)])
    func `回収率は払戻合計を購入合計で割った値で購入合計が 0 なら求めない`(bets: [(Int, Int)], rate: Double?) {
        #expect(race(bets: bets.map { (purchase: $0.0, payout: $0.1) }).returnRate == rate)
    }

    // MARK: - 着順

    @Test(arguments: [1, 18, 0, -1])
    func 着順が未入力のレースではどの馬番にも着順が無い(horseNumber: Int) {
        // 着順欄の 0 は「未入力」を意味するため、馬番 0 と誤って一致してはならない
        let race = Race()
        container.mainContext.insert(race)
        #expect(race.finishPosition(forHorseNumber: horseNumber) == nil)
    }

    @Test(arguments: [(5, 1), (3, 2), (8, 3), (4, 4), (1, nil), (0, nil)] as [(Int, Int?)])
    func 出走馬の着順からレースの着順と馬番が導出される(horseNumber: Int, position: Int?) {
        let ctx = container.mainContext
        let race = Race(); ctx.insert(race)
        ctx.insert(RaceEntry(race: race, horseNumber: 5, horseName: "A", finishPosition: 1))
        ctx.insert(RaceEntry(race: race, horseNumber: 3, horseName: "B", finishPosition: 2))
        ctx.insert(RaceEntry(race: race, horseNumber: 8, horseName: "C", finishPosition: 3))
        ctx.insert(RaceEntry(race: race, horseNumber: 4, horseName: "D", finishPosition: 4))
        ctx.insert(RaceEntry(race: race, horseNumber: 1, horseName: "E"))
        #expect(race.firstPlaceHorseNumber == 5)
        #expect(race.secondPlaceHorseNumber == 3)
        #expect(race.thirdPlaceHorseNumber == 8)
        #expect(race.finishPosition(forHorseNumber: horseNumber) == position)
    }

    @Test func 着順の馬番を付け替えると元の馬の着順が解除される() {
        let ctx = container.mainContext
        let race = Race(); ctx.insert(race)
        let horse1 = RaceEntry(race: race, horseNumber: 1, horseName: "A", finishPosition: 1)
        let horse2 = RaceEntry(race: race, horseNumber: 2, horseName: "B")
        ctx.insert(horse1); ctx.insert(horse2)

        race.setFinishHorseNumber(2, forPosition: 1)
        #expect(horse1.finishPosition == nil)
        #expect(horse2.finishPosition == 1)
        #expect(race.firstPlaceHorseNumber == 2)

        race.setFinishHorseNumber(0, forPosition: 1)
        #expect(horse2.finishPosition == nil)
        #expect(race.firstPlaceHorseNumber == 0)
    }

    // MARK: - レースと馬券の関連

    @Test func `馬券を挿入するとレースの馬券一覧に加わり収支に反映される`() throws {
        let ctx = container.mainContext
        let race = Race(); ctx.insert(race)
        let bet = Bet(race: race, payoutAmount: 3000); ctx.insert(bet)
        ctx.insert(BetSelection(bet: bet, selection: "1", unitPrice: 1000, combinationCount: 1))
        try ctx.save()
        #expect(race.bets?.count == 1)
        #expect(race.balance == 2000)
    }

    @Test func レースを削除すると紐づく馬券と買い目も削除される() throws {
        let ctx = container.mainContext
        let race = Race(); ctx.insert(race)
        let bet = Bet(race: race); ctx.insert(bet)
        ctx.insert(BetSelection(bet: bet, selection: "1", unitPrice: 1000))
        try ctx.save()
        ctx.delete(race)
        try ctx.save()
        #expect(try ctx.fetch(FetchDescriptor<Bet>()).isEmpty)
        #expect(try ctx.fetch(FetchDescriptor<BetSelection>()).isEmpty)
    }
}
