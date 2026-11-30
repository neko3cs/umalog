//
//  RecordDeletionTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import SwiftData
import Testing
@testable import umalog

/// レース・出走馬・馬券の削除と、取り消しによる関連する子の記録ごとの復元。
@MainActor
struct 記録の削除Test {
    let container: ModelContainer
    let undoManager = UndoManager()

    init() throws {
        container = try InMemoryStore.makeContainer()
        TicketType.insertMissingPresets(into: container.mainContext)
        Venue.insertMissingPresets(into: container.mainContext)
    }

    /// 出走馬 2 頭と、買い目 2 件の馬券を 1 枚持つレースを保存する。
    /// - Returns: 保存したレース。
    private func savedRace() throws -> Race {
        let ctx = container.mainContext
        let venue = try #require(try ctx.fetch(FetchDescriptor<Venue>()).first { $0.name == "東京" })
        let umaren = try #require(try ctx.fetch(FetchDescriptor<TicketType>()).first { $0.name == "馬連" })
        let race = Race(venue: venue, raceNumber: 11, raceName: "天皇賞", category: "central", memo: "メモ")
        ctx.insert(race)
        ctx.insert(RaceEntry(race: race, horseNumber: 1, horseName: "ウマA", predictionMark: "◎"))
        ctx.insert(RaceEntry(race: race, horseNumber: 2, horseName: "ウマB", sortIndex: 1))
        let bet = Bet(race: race, purchaseAmount: 400, payoutAmount: 1200)
        ctx.insert(bet)
        ctx.insert(BetSelection(bet: bet, ticketType: umaren, ticketTypeName: "馬連", selection: "1-2", unitPrice: 300))
        ctx.insert(BetSelection(bet: bet, ticketTypeName: "単勝", selection: "1", unitPrice: 100, sortIndex: 1))
        try ctx.save()
        return race
    }

    /// 指定した型の記録の件数。
    private func count<T: PersistentModel>(_: T.Type) throws -> Int {
        try container.mainContext.fetchCount(FetchDescriptor<T>())
    }

    @Test func レースを削除すると出走馬と馬券と買い目も消え取り消すと子の記録ごと戻る() throws {
        let race = try savedRace()

        RecordDeletion.deleteRace(race, in: container.mainContext, undoManager: undoManager)
        try container.mainContext.save()

        #expect(try count(Race.self) == 0)
        #expect(try count(RaceEntry.self) == 0)
        #expect(try count(Bet.self) == 0)
        #expect(try count(BetSelection.self) == 0)
        #expect(undoManager.undoActionName == "レースを削除")

        undoManager.undo()

        let restored = try #require(try container.mainContext.fetch(FetchDescriptor<Race>()).first)
        #expect(restored.raceName == "天皇賞")
        #expect(restored.memo == "メモ")
        #expect(restored.venue?.name == "東京")
        #expect(restored.entries?.map(\.horseName).sorted() == ["ウマA", "ウマB"])
        let bet = try #require(restored.bets?.first)
        #expect(bet.payoutAmount == 1200)
        let selections = (bet.selections ?? []).sorted { $0.sortIndex < $1.sortIndex }
        #expect(selections.map(\.selection) == ["1-2", "1"])
        #expect(selections.first?.ticketType?.name == "馬連")
    }

    @Test func 出走馬を削除して取り消すと同じ内容で元のレースに戻る() throws {
        let race = try savedRace()
        let entry = try #require(race.entries?.first { $0.horseNumber == 1 })

        RecordDeletion.deleteEntry(entry, of: race, in: container.mainContext, undoManager: undoManager)
        try container.mainContext.save()
        #expect(race.entries?.map(\.horseNumber) == [2])
        #expect(undoManager.undoActionName == "出走馬を削除")

        undoManager.undo()

        let restored = try #require(race.entries?.first { $0.horseNumber == 1 })
        #expect(restored.horseName == "ウマA")
        #expect(restored.mark == .honmei)
        #expect(!container.mainContext.hasChanges)
    }

    @Test func 馬券を削除すると買い目も消え取り消すと買い目ごと元のレースに戻る() throws {
        let race = try savedRace()
        let bet = try #require(race.bets?.first)

        RecordDeletion.deleteBet(bet, of: race, in: container.mainContext, undoManager: undoManager)
        try container.mainContext.save()
        #expect(try count(Bet.self) == 0)
        #expect(try count(BetSelection.self) == 0)
        #expect(undoManager.undoActionName == "馬券を削除")

        undoManager.undo()

        let restored = try #require(race.bets?.first)
        #expect(restored.purchaseAmount == 400)
        #expect(restored.selections?.count == 2)
        #expect(!container.mainContext.hasChanges)
    }

    @Test func 取り消しを登録しなくても削除できる() throws {
        let race = try savedRace()
        let bet = try #require(race.bets?.first)
        let entry = try #require(race.entries?.first)

        RecordDeletion.deleteBet(bet, of: race, in: container.mainContext, undoManager: nil)
        RecordDeletion.deleteEntry(entry, of: race, in: container.mainContext, undoManager: nil)
        RecordDeletion.deleteRace(race, in: container.mainContext, undoManager: nil)
        try container.mainContext.save()

        #expect(try count(Race.self) == 0)
        #expect(try count(RaceEntry.self) == 0)
    }

    @Test func 親のレースも削除されていたら出走馬と馬券の取り消しでは何も戻さない() throws {
        let race = try savedRace()
        let entry = try #require(race.entries?.first)
        let bet = try #require(race.bets?.first)
        RecordDeletion.deleteEntry(entry, of: race, in: container.mainContext, undoManager: undoManager)
        RecordDeletion.deleteBet(bet, of: race, in: container.mainContext, undoManager: undoManager)
        container.mainContext.delete(race)
        try container.mainContext.save()

        undoManager.undo()

        #expect(try count(RaceEntry.self) == 0)
        #expect(try count(Bet.self) == 0)
    }
}
