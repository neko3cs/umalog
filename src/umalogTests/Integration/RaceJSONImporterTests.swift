//
//  RaceJSONImporterTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/10/28.
//

import Foundation
import SwiftData
import Testing
@testable import umalog

@MainActor
struct JSON取り込みTest {
    let container: ModelContainer

    init() throws {
        let schema = Schema([Race.self, Bet.self, BetSelection.self, RaceEntry.self, Venue.self, TicketType.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
        Venue.insertMissingPresets(into: container.mainContext)
    }

    /// テキストを解析して既存データと照合する。
    /// - Parameter text: 取り込むテキスト。
    /// - Returns: 取り込み計画。
    private func plan(_ text: String) throws -> RaceImportPlan {
        try RaceJSONImporter.makePlan(for: RaceJSONImporter.parse(text), in: container.mainContext)
    }

    /// 全レースを取得する。
    /// - Returns: 保存されている全レース。
    private func races() throws -> [Race] {
        try container.mainContext.fetch(FetchDescriptor<Race>())
    }

    /// 既存のレースを指定して更新の取り込み計画を作る。
    /// - Parameters:
    ///   - text: 取り込むテキスト。
    ///   - target: 更新するレース。
    /// - Returns: 取り込み計画。
    private func updatePlan(_ text: String, target: Race) throws -> RaceImportPlan {
        try RaceJSONImporter.makePlan(for: RaceJSONImporter.parse(text), in: container.mainContext, target: target)
    }

    /// 既存のレースが無い状態から `json()` のレースを登録する。
    /// - Returns: 登録したレース。
    private func importInitialRace() throws -> Race {
        try RaceJSONImporter.apply(plan(RaceJSONFixture.json()), in: container.mainContext)
    }

    // MARK: - 追加（レース一覧から）

    @Test func 同じレースが無ければレースと出走馬が新規作成になる() throws {
        let plan = try plan(RaceJSONFixture.json())
        #expect(plan.raceKind == .create)
        #expect(plan.entries.map(\.kind) == [.create, .create])
        #expect(plan.hasChanges)
    }

    @Test func 差分を計算しただけでは何も保存されない() throws {
        _ = try plan(RaceJSONFixture.json())
        #expect(try races().isEmpty)
        #expect(try container.mainContext.fetch(FetchDescriptor<RaceEntry>()).isEmpty)
    }

    @Test func 登録済みのレースと日付と競馬場とレース番号が同じならエラーになり何も変わらない() throws {
        _ = try importInitialRace()
        let error = try #require(throws: RaceImportError.self) {
            try plan(RaceJSONFixture.json(race: { $0["distance"] = 2400 }))
        }
        #expect(error.issues.map(\.path) == ["race"])
        #expect(error.issues.first?.message.contains("既に登録されています") == true)
        #expect(try races().count == 1)
        #expect(try races().first?.distance == 2000)
    }

    @Test func 時刻付きで手入力したレースとも同じ日付ならエラーになる() throws {
        let ctx = container.mainContext
        let tokyo = try #require(try ctx.fetch(FetchDescriptor<Venue>()).first { $0.name == "東京" })
        let date = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 15, minute: 40)))
        ctx.insert(Race(date: date, venue: tokyo, raceNumber: 11, raceName: "手入力"))
        #expect(throws: RaceImportError.self) { try plan(RaceJSONFixture.json()) }
    }

    @Test(arguments: [
        ("date", "2026-10-26" as any Sendable), ("venue", "京都" as any Sendable), ("raceNumber", 10 as any Sendable),
    ])
    func 日付か競馬場かレース番号が違えば別のレースとして新規作成になる(key: String, value: any Sendable) throws {
        _ = try importInitialRace()
        #expect(try plan(RaceJSONFixture.json(race: { $0[key] = value })).raceKind == .create)
    }

    // MARK: - 更新（レース詳細から）

    @Test func 同じ内容で更新すると変更なしになる() throws {
        let plan = try updatePlan(RaceJSONFixture.json(), target: importInitialRace())
        #expect(plan.raceKind == .unchanged)
        #expect(plan.entries.map(\.kind) == [.unchanged, .unchanged])
        #expect(plan.hasChanges == false)
    }

    @Test func 変わったフィールドだけが更新として出る() throws {
        let plan = try updatePlan(RaceJSONFixture.json(
            race: { $0["trackCondition"] = "重"; $0["firstPlaceHorseNumber"] = 2 },
            entries: [RaceJSONFixture.entryObject(1, "ウマA", mark: "○"), RaceJSONFixture.entryObject(2, "ウマB", mark: "○")],
        ), target: importInitialRace())
        #expect(plan.raceKind == .update)
        #expect(plan.raceChanges == [
            RaceImportFieldChange(label: "馬場状態", oldValue: "良", newValue: "重"),
            RaceImportFieldChange(label: "1着", oldValue: "未確定", newValue: "2番"),
        ])
        #expect(plan.entries.map(\.kind) == [.update, .unchanged])
        #expect(plan.entries.first?.changes == [RaceImportFieldChange(label: "印", oldValue: "◎", newValue: "○")])
    }

    @Test func `新しい馬番は新規作成になり JSON に無い馬番は削除になる`() throws {
        let plan = try updatePlan(
            RaceJSONFixture.json(entries: [RaceJSONFixture.entryObject(1, "ウマA", mark: "◎"), RaceJSONFixture.entryObject(3, "ウマC")]), target: importInitialRace(),
        )
        #expect(plan.entries.map(\.horseNumber) == [1, 2, 3])
        #expect(plan.entries.map(\.kind) == [.unchanged, .delete, .create])
    }

    @Test func `更新では JSON の日付と競馬場とレース番号が違っても指定したレースが更新されそれらは変わらない`() throws {
        let race = try importInitialRace()
        let plan = try updatePlan(
            RaceJSONFixture.json(race: { $0["date"] = "2026-10-26"; $0["venue"] = "京都"; $0["raceNumber"] = 10; $0["distance"] = 2400 }),
            target: race,
        )
        #expect(plan.existingRace === race)
        #expect(plan.raceChanges == [RaceImportFieldChange(label: "距離", oldValue: "2000m", newValue: "2400m")])

        try RaceJSONImporter.apply(plan, in: container.mainContext)
        #expect(try races().count == 1)
        #expect(race.distance == 2400)
        #expect(race.venue?.name == "東京")
        #expect(race.raceNumber == 11)
        #expect(race.category == "central")
        let day = Calendar.current.dateComponents([.month, .day], from: race.date)
        #expect(day.month == 10 && day.day == 25)
    }

    @Test func 競馬場が未選択のレースも更新できる() throws {
        let ctx = container.mainContext
        let race = Race(raceNumber: 3, raceName: "手入力", category: "local")
        ctx.insert(race)
        try RaceJSONImporter.apply(updatePlan(RaceJSONFixture.json(), target: race), in: ctx)
        #expect(race.raceName == "天皇賞（秋）")
        #expect(race.venue == nil)
        #expect(race.category == "local")
        #expect(race.entries?.count == 2)
    }

    // MARK: - 保存

    @Test func 新規作成を保存するとレースと出走馬が登録され区分は競馬場から決まる() throws {
        let race = try RaceJSONImporter.apply(plan(RaceJSONFixture.json(race: { $0["venue"] = "大井"; $0["firstPlaceHorseNumber"] = 1 })), in: container.mainContext)
        #expect(try races().count == 1)
        #expect(race.venue?.name == "大井")
        #expect(race.category == "local")
        #expect(race.grade == "G1")
        #expect(race.firstPlaceHorseNumber == 1)
        let entries = (race.entries ?? []).sorted { $0.horseNumber < $1.horseNumber }
        #expect(entries.map(\.horseName) == ["ウマA", "ウマB"])
        #expect(entries.map(\.mark) == [.honmei, .taikou])
        #expect(entries.map(\.jockeyName) == ["騎手1", "騎手2"])
        #expect(Set(entries.map(\.sortIndex)).count == 2)
    }

    @Test func 更新を保存すると出走馬が追加削除され馬券は残る() throws {
        let ctx = container.mainContext
        let race = try importInitialRace()
        ctx.insert(Bet(race: race))
        try ctx.save()

        try RaceJSONImporter.apply(updatePlan(RaceJSONFixture.json(
            race: { $0["distance"] = 2400; $0["firstPlaceHorseNumber"] = 3 },
            entries: [RaceJSONFixture.entryObject(1, "ウマA", mark: ""), RaceJSONFixture.entryObject(3, "ウマC", mark: "▲")],
        ), target: race), in: ctx)

        #expect(try races().count == 1)
        #expect(race.distance == 2400)
        #expect(race.firstPlaceHorseNumber == 3)
        let entries = (race.entries ?? []).sorted { $0.horseNumber < $1.horseNumber }
        #expect(entries.map(\.horseNumber) == [1, 3])
        #expect(entries.map(\.mark) == [nil, .tanana])
        #expect(entries.map(\.finishPosition) == [nil, 1])
        #expect(try ctx.fetch(FetchDescriptor<RaceEntry>()).count == 2)
        #expect(race.bets?.count == 1)
    }
}

// MARK: - 貼り付けたテキストの確認

extension JSON取り込みTest {
    @Test func 確認すると検証に通ったテキストから取り込み計画を作り何も保存しない() throws {
        let plan = try RaceJSONImporter.check(RaceJSONFixture.json(), in: container.mainContext, target: nil).get()
        #expect(plan.raceKind == .create)
        #expect(plan.entries.count == 2)
        #expect(try races().isEmpty)
    }

    @Test func 確認で不正な値があれば原因のフィールドを返す() {
        let result = RaceJSONImporter.check(
            RaceJSONFixture.json(entries: [RaceJSONFixture.entryObject(1, "ウマA", mark: "X")]),
            in: container.mainContext, target: nil,
        )
        guard case let .failure(error) = result else {
            Issue.record("エラーにならなかった")
            return
        }
        #expect(error.issues.map(\.path) == ["entries[0].mark"])
    }

    @Test func `確認で一覧から登録済みのレースを取り込むとエラーを返す`() throws {
        _ = try RaceJSONImporter.apply(plan(RaceJSONFixture.json()), in: container.mainContext)
        let result = RaceJSONImporter.check(RaceJSONFixture.json(), in: container.mainContext, target: nil)
        guard case .failure = result else {
            Issue.record("エラーにならなかった")
            return
        }
    }
}
