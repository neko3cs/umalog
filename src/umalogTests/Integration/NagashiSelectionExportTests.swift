//
//  NagashiSelectionExportTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/10/19.
//

import Foundation
import SwiftData
import Testing
@testable import umalog
import ZIPFoundation

@MainActor
struct 流し買い目エクスポートTest {
    let container: ModelContainer

    init() throws {
        let schema = Schema([Race.self, Bet.self, BetSelection.self, RaceEntry.self, Venue.self, TicketType.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
    }

    @Test func 流しの買い目はカンマを含むためcsvでクォートされる() {
        let ctx = container.mainContext
        let race = Race(raceNumber: 1); ctx.insert(race)
        let bet = Bet(race: race, purchaseAmount: 300); ctx.insert(bet)
        let sel = BetSelection(bet: bet, ticketTypeName: "馬単", selection: "1>2,3,4[1着流し]", combinationCount: 3)
        ctx.insert(sel)
        bet.selections = [sel]
        race.bets = [bet]
        #expect(CSVExporter.betSelectionsCSV([race]).contains("\"1>2,3,4[1着流し]\""))
    }

    @Test func 流しの買い目がzipエクスポートとインポートで欠落なく復元される() throws {
        let exportCtx = container.mainContext
        let race = Race(raceNumber: 11, raceName: "流しレース")
        exportCtx.insert(race)
        let bet = Bet(race: race, purchaseAmount: 3900); exportCtx.insert(bet)
        let selections = [
            ("馬連", "1>2,3,4[流し]", 3),
            ("三連単", "1>2,3,4,5[流しマルチ]", 36),
            ("三連単", "1,2>3,4,5[1・3着流し]", 3),
        ]
        bet.selections = selections.enumerated().map { idx, item in
            let sel = BetSelection(
                bet: bet, ticketTypeName: item.0, selection: item.1,
                unitPrice: 100, combinationCount: item.2, sortIndex: idx,
            )
            exportCtx.insert(sel)
            return sel
        }
        race.bets = [bet]

        let url = try ZipExporter.export(races: [race])
        defer { try? FileManager.default.removeItem(at: url) }

        let schema = Schema([Race.self, Bet.self, BetSelection.self, RaceEntry.self, Venue.self, TicketType.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let importContainer = try ModelContainer(for: schema, configurations: [config])
        let importCtx = importContainer.mainContext
        try ZipImporter.importZip(from: url, context: importCtx)

        let restored = try importCtx.fetch(FetchDescriptor<BetSelection>()).sorted { $0.sortIndex < $1.sortIndex }
        #expect(restored.map(\.ticketTypeName) == selections.map(\.0))
        #expect(restored.map(\.selection) == selections.map(\.1))
        #expect(restored.map(\.combinationCount) == selections.map(\.2))
    }

    @Test func レガシーフォーマットのzipインポートで流しの点数が算出される() throws {
        let racesCSV = """
        date,venue,race_number,race_name,distance,track_type,track_condition,category
        2026/10/19,,1,,1600,芝,良,中央
        """
        let entriesCSV = "date,venue,race_number,horse_number,horse_name,jockey_name,trainer_name,prediction_mark"
        let legacyBetsCSV = """
        date,venue,race_number,ticket_type,selection,unit_price,combination_count,purchase_amount,payout_amount,balance
        2026/10/19,,1,馬単,"1>2,3,4[流しマルチ]",100,6,600,0,-600
        """
        let zipURL = FileManager.default.temporaryDirectory.appendingPathComponent("legacy_nagashi_test.zip")
        try? FileManager.default.removeItem(at: zipURL)
        let archive = try Archive(url: zipURL, accessMode: .create)
        defer { try? FileManager.default.removeItem(at: zipURL) }

        func addEntry(name: String, content: String) throws {
            let data = Data(content.utf8)
            try archive.addEntry(
                with: name, type: .file, uncompressedSize: Int64(data.count),
            ) { _, size in data.subdata(in: 0 ..< size) }
        }
        try addEntry(name: "races.csv", content: racesCSV)
        try addEntry(name: "entries.csv", content: entriesCSV)
        try addEntry(name: "bets.csv", content: legacyBetsCSV)

        try ZipImporter.importZip(from: zipURL, context: container.mainContext)

        let selections = try container.mainContext.fetch(FetchDescriptor<BetSelection>())
        #expect(selections.count == 1)
        #expect(selections.first?.selection == "1>2,3,4[流しマルチ]")
        #expect(selections.first?.combinationCount == 6)
    }
}
