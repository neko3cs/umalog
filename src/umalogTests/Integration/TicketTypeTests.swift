//
//  TicketTypeTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/10/28.
//

import Foundation
import SwiftData
import Testing
@testable import umalog

@MainActor
struct 券種Test {
    let container: ModelContainer

    init() throws {
        let schema = Schema([Race.self, Bet.self, BetSelection.self, RaceEntry.self, Venue.self, TicketType.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
    }

    /// 券種マスターを表示順に取得する。
    /// - Returns: 表示順に並べた券種名と表示順の組。
    private func fetchTicketTypes() throws -> [(name: String, sortIndex: Int)] {
        let descriptor = FetchDescriptor<TicketType>(sortBy: [SortDescriptor(\.sortIndex)])
        return try container.mainContext.fetch(descriptor).map { ($0.name, $0.sortIndex) }
    }

    // MARK: - 初期値

    @Test func 券種のデフォルトソート順がゼロである() {
        let ticketType = TicketType(name: "単勝")
        container.mainContext.insert(ticketType)
        #expect(ticketType.sortIndex == 0)
    }

    // MARK: - プリセットの投入

    @Test func 券種マスターが空なら全券種がプリセットの順に追加される() throws {
        let inserted = TicketType.insertMissingPresets(into: container.mainContext)
        #expect(inserted)
        let ticketTypes = try fetchTicketTypes()
        #expect(ticketTypes.map(\.name) == defaultTicketTypeNames.map(\.name))
        #expect(ticketTypes.map(\.sortIndex) == defaultTicketTypeNames.map(\.sortIndex))
    }

    @Test func 既存ユーザーには足りない券種だけが既存の並び順の後ろに追加される() throws {
        let ctx = container.mainContext
        // 旧バージョンのプリセット 8 券種を、ユーザーが並び替えた状態
        let oldNames = ["三連単", "単勝", "複勝", "枠連", "馬連", "ワイド", "馬単", "三連複"]
        for (index, name) in oldNames.enumerated() {
            ctx.insert(TicketType(name: name, sortIndex: index))
        }
        let inserted = TicketType.insertMissingPresets(into: ctx)
        #expect(inserted)
        let ticketTypes = try fetchTicketTypes()
        #expect(ticketTypes.map(\.name) == oldNames + ["枠単", "応援馬券"])
        #expect(ticketTypes.suffix(2).map(\.sortIndex) == [8, 9])
    }

    @Test func 削除済みの券種は既存の表示順の最大値の後ろに追加される() throws {
        let ctx = container.mainContext
        ctx.insert(TicketType(name: "馬連", sortIndex: 3))
        ctx.insert(TicketType(name: "独自の券種", sortIndex: 10))
        TicketType.insertMissingPresets(into: ctx)
        let ticketTypes = try fetchTicketTypes()
        #expect(ticketTypes.count == defaultTicketTypeNames.count + 1)
        #expect(ticketTypes.prefix(2).map(\.name) == ["馬連", "独自の券種"])
        #expect(ticketTypes.dropFirst(2).map(\.sortIndex) == Array(11 ... 19))
        #expect(ticketTypes.count(where: { $0.name == "馬連" }) == 1)
    }

    @Test func 全券種がそろっていれば何も追加しない() throws {
        let ctx = container.mainContext
        TicketType.insertMissingPresets(into: ctx)
        let inserted = TicketType.insertMissingPresets(into: ctx)
        #expect(inserted == false)
        #expect(try fetchTicketTypes().count == defaultTicketTypeNames.count)
    }

    // MARK: - isPreset

    @Test(arguments: defaultTicketTypeNames.map(\.name))
    func アプリが扱う券種はプリセットとみなされる(name: String) {
        let ticketType = TicketType(name: name)
        container.mainContext.insert(ticketType)
        #expect(ticketType.isPreset)
    }

    @Test func 旧設定画面で追加された任意名の券種はプリセットとみなされない() {
        let ticketType = TicketType(name: "WIN5")
        container.mainContext.insert(ticketType)
        #expect(ticketType.isPreset == false)
    }
}
