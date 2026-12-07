//
//  BetModelTests.swift
//  umalog
//
//  Created by neko3cs on 2026/06/12.
//

import SwiftData
import Testing
@testable import umalog

@MainActor
struct 馬券モデルTest {
    let container: ModelContainer

    init() throws {
        let schema = Schema([Race.self, Bet.self, BetSelection.self, RaceEntry.self, Venue.self, TicketType.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
    }

    // MARK: - purchaseAmount / balance

    @Test(arguments: [(1000, 2500, 1500), (1000, 0, -1000), (800, 800, 0)])
    func 馬券の収支が払戻額から購入額を引いた値になる(purchase: Int, payout: Int, balance: Int) {
        let ctx = container.mainContext
        let bet = Bet(payoutAmount: payout); ctx.insert(bet)
        ctx.insert(BetSelection(bet: bet, selection: "1", unitPrice: purchase, combinationCount: 1))
        #expect(bet.purchaseAmount == purchase)
        #expect(bet.balance == balance)
    }

    @Test func 馬券の購入額は配下の買い目の購入額合計から導出される() {
        let ctx = container.mainContext
        let bet = Bet(payoutAmount: 0); ctx.insert(bet)
        ctx.insert(BetSelection(bet: bet, selection: "1,2,3[BOX]", unitPrice: 100, combinationCount: 3, sortIndex: 0))
        ctx.insert(BetSelection(bet: bet, selection: "1", unitPrice: 500, combinationCount: 1, sortIndex: 1))
        #expect(bet.purchaseAmount == 800)
    }

    @Test func 買い目を持たない旧形式の馬券は互換フィールドから購入額を導出する() {
        let bet = Bet(ticketTypeName: "三連複", selection: "1,2,3,4[BOX]", unitPrice: 200)
        container.mainContext.insert(bet)
        #expect(bet.purchaseAmount == 800)
    }

    // MARK: - displayTicketTypeName

    @Test func 券種が設定されている場合は保存された券種名より券種の名前が表示される() {
        let ctx = container.mainContext
        let ticketType = TicketType(name: "馬連"); ctx.insert(ticketType)
        let bet = Bet(ticketType: ticketType, ticketTypeName: "これは使われない"); ctx.insert(bet)
        #expect(bet.displayTicketTypeName == "馬連")
    }

    @Test func 券種がnilの場合に保存された券種名が表示される() {
        let bet = Bet(ticketType: nil, ticketTypeName: "カスタム券種")
        container.mainContext.insert(bet)
        #expect(bet.displayTicketTypeName == "カスタム券種")
    }

    // MARK: - 初期値

    @Test func `馬券と買い目の単価の初期値は 100 円で買い目の購入額も 100 円になる`() {
        let ctx = container.mainContext
        let bet = Bet(); ctx.insert(bet)
        let sel = BetSelection(); ctx.insert(sel)
        #expect(bet.unitPrice == 100)
        #expect(sel.unitPrice == 100)
        #expect(sel.purchaseAmount == 100)
    }

    // MARK: - combinationCount（インスタンスプロパティ）

    @Test func インスタンスの組合せ数が買い目と券種を反映する() {
        let bet = Bet(ticketTypeName: "三連複", selection: "1,2,3,4[BOX]")
        container.mainContext.insert(bet)
        #expect(bet.combinationCount == 4)
    }

    // MARK: - BetSelection

    @Test(arguments: [(100, 6, 600), (200, 1, 200), (100, 0, 0)])
    func 買い目の購入額が単価と組合せ数の積になる(unitPrice: Int, combinationCount: Int, expected: Int) {
        let sel = BetSelection(unitPrice: unitPrice, combinationCount: combinationCount)
        container.mainContext.insert(sel)
        #expect(sel.purchaseAmount == expected)
    }

    @Test func 買い目の表示券種名は券種が設定されている場合に優先される() {
        let ctx = container.mainContext
        let ticketType = TicketType(name: "単勝"); ctx.insert(ticketType)
        let sel = BetSelection(ticketType: ticketType, ticketTypeName: "fallback"); ctx.insert(sel)
        #expect(sel.displayTicketTypeName == "単勝")
    }

    @Test func 買い目の表示券種名は券種がnilの場合に保存名にフォールバックする() {
        let sel = BetSelection(ticketType: nil, ticketTypeName: "カスタム")
        container.mainContext.insert(sel)
        #expect(sel.displayTicketTypeName == "カスタム")
    }
}
