//
//  FormInputSaveTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import SwiftData
import Testing
@testable import umalog

/// レース・出走馬・馬券の入力フォームで、保存した記録を開き直して編集し、上書き保存する。
@MainActor
struct 入力フォームの保存Test {
    let container: ModelContainer

    init() throws {
        container = try InMemoryStore.makeContainer()
        Venue.insertMissingPresets(into: container.mainContext)
        TicketType.insertMissingPresets(into: container.mainContext)
    }

    /// 競馬場マスタから名前で競馬場を取り出す。
    private func venue(_ name: String) throws -> Venue {
        try #require(try container.mainContext.fetch(FetchDescriptor<Venue>()).first { $0.name == name })
    }

    /// 券種マスタから名前で券種を取り出す。
    private func ticketType(_ name: String) throws -> TicketType {
        try #require(try container.mainContext.fetch(FetchDescriptor<TicketType>()).first { $0.name == name })
    }

    /// 保存されている唯一のレース。
    private func onlyRace() throws -> Race {
        let races = try container.mainContext.fetch(FetchDescriptor<Race>())
        try #require(races.count == 1)
        return races[0]
    }

    // MARK: - レース

    @Test func 新しいレースを保存すると区分は競馬場から決まり保存が確定する() throws {
        var input = RaceInput()
        input.venue = try venue("大井")
        input.raceNumber = 11
        input.raceName = "東京大賞典"
        input.grade = RaceGrade.g1.rawValue

        input.save(editing: nil, in: container.mainContext)

        let race = try onlyRace()
        #expect(race.raceName == "東京大賞典")
        #expect(race.category == "local")
        #expect(race.grade == "G1")
        #expect(!container.mainContext.hasChanges)
    }

    @Test func 競馬場を選ばない新しいレースは中央になる() throws {
        RaceInput().save(editing: nil, in: container.mainContext)
        #expect(try onlyRace().category == "central")
    }

    @Test func 保存したレースを開き直して編集すると入力が上書きされ競馬場を外すと元の区分のまま残る() throws {
        var input = RaceInput()
        input.venue = try venue("シャティン")
        input.save(editing: nil, in: container.mainContext)
        let race = try onlyRace()

        var edit = RaceInput(race: race)
        #expect(edit.venue?.name == "シャティン")
        edit.venue = nil
        edit.distance = 2400
        edit.trackType = TrackType.dirt.rawValue
        edit.trackCondition = "重"
        edit.save(editing: race, in: container.mainContext)

        #expect(race.venue == nil)
        #expect(race.category == "overseas")
        #expect(race.distance == 2400)
        #expect(race.trackType == "dirt")
        #expect(race.trackCondition == "重")
    }

    @Test func レースの編集で着順を変更すると出走馬の着順に反映される() {
        let race = Race(); container.mainContext.insert(race)
        let horse1 = RaceEntry(race: race, horseNumber: 1, horseName: "ウマ1", finishPosition: 1)
        let horse2 = RaceEntry(race: race, horseNumber: 2, horseName: "ウマ2")
        let horse3 = RaceEntry(race: race, horseNumber: 3, horseName: "ウマ3")
        container.mainContext.insert(horse1)
        container.mainContext.insert(horse2)
        container.mainContext.insert(horse3)

        var edit = RaceInput(race: race)
        #expect(edit.firstPlaceHorseNumber == 1)
        edit.firstPlaceHorseNumber = 2
        edit.secondPlaceHorseNumber = 3
        edit.thirdPlaceHorseNumber = 1
        edit.save(editing: race, in: container.mainContext)

        #expect(horse2.finishPosition == 1)
        #expect(horse3.finishPosition == 2)
        #expect(horse1.finishPosition == 3)
        #expect(race.firstPlaceHorseNumber == 2)
        #expect(race.secondPlaceHorseNumber == 3)
        #expect(race.thirdPlaceHorseNumber == 1)

        // 既に 3 着に入っている馬を 2 着へ移すと、元の 3 着は自動的に未入力になる
        var move = RaceInput(race: race)
        move.secondPlaceHorseNumber = 1
        #expect(move.thirdPlaceHorseNumber == 0)
        move.save(editing: race, in: container.mainContext)
        #expect(race.secondPlaceHorseNumber == 1)
        #expect(race.thirdPlaceHorseNumber == 0)
    }

    // MARK: - 出走馬

    @Test func 新しい出走馬の馬番は既存の最大馬番の次になり保存すると並び順が末尾になる() throws {
        let race = Race(); container.mainContext.insert(race)
        #expect(EntryInput(nextIn: race).horseNumber == 1)
        container.mainContext.insert(RaceEntry(race: race, horseNumber: 7, horseName: "ウマ7"))

        var input = EntryInput(nextIn: race)
        #expect(input.horseNumber == 8)
        input.horseName = "ウマ8"
        input.toggleMark(.tanana)
        input.save(editing: nil, race: race, in: container.mainContext)

        let saved = try #require(race.entries?.first { $0.horseNumber == 8 })
        #expect(saved.mark == .tanana)
        #expect(saved.sortIndex == 1)
        #expect(!container.mainContext.hasChanges)
    }

    @Test func 保存した出走馬を開き直して印を外すと印なしで上書きされる() {
        let race = Race(); container.mainContext.insert(race)
        let entry = RaceEntry(race: race, horseNumber: 3, horseName: "ウマ3", jockeyName: "騎手", predictionMark: "◎")
        container.mainContext.insert(entry)

        var input = EntryInput(entry: entry)
        #expect(input.mark == .honmei)
        input.toggleMark(.honmei)
        input.trainerName = "調教師"
        input.save(editing: entry, race: race, in: container.mainContext)

        #expect(entry.mark == nil)
        #expect(entry.predictionMark == nil)
        #expect(entry.jockeyName == "騎手")
        #expect(entry.trainerName == "調教師")
        #expect(race.entries?.count == 1)
    }

    @Test func 出走馬の登録と編集で着順を設定および解除できる() throws {
        let race = Race(); container.mainContext.insert(race)
        var input = EntryInput(nextIn: race)
        input.horseName = "ウマ1"
        input.finishPosition = 4
        input.save(editing: nil, race: race, in: container.mainContext)

        let saved = try #require(race.entries?.first)
        #expect(saved.finishPosition == 4)

        var edit = EntryInput(entry: saved)
        #expect(edit.finishPosition == 4)
        edit.finishPosition = 1
        edit.save(editing: saved, race: race, in: container.mainContext)
        #expect(saved.finishPosition == 1)
        #expect(race.firstPlaceHorseNumber == 1)

        var clear = EntryInput(entry: saved)
        clear.finishPosition = nil
        clear.save(editing: saved, race: race, in: container.mainContext)
        #expect(saved.finishPosition == nil)
        #expect(race.firstPlaceHorseNumber == 0)
    }

    // MARK: - 馬券

    @Test func 新しい馬券を保存すると買い目ごとに点数と購入額が記録され保存が確定する() throws {
        let race = Race(); container.mainContext.insert(race)
        var input = BetInput()
        try input.commit(BetSelectionDraft(ticketType: ticketType("馬連"), selection: "1,2,3[BOX]", unitPrice: 100), replacing: nil)
        try input.commit(BetSelectionDraft(ticketType: ticketType("単勝"), selection: "1", unitPrice: 500), replacing: nil)
        input.payoutAmount = 2000

        input.save(editing: nil, race: race, in: container.mainContext)

        let bet = try #require(race.bets?.first)
        #expect(bet.purchaseAmount == 800)
        #expect(bet.payoutAmount == 2000)
        let selections = (bet.selections ?? []).sorted { $0.sortIndex < $1.sortIndex }
        #expect(selections.map(\.ticketTypeName) == ["馬連", "単勝"])
        #expect(selections.map(\.combinationCount) == [3, 1])
        #expect(!container.mainContext.hasChanges)
    }

    @Test(arguments: [1, 3])
    func 保存した馬券を開き直して買い目を増減すると並び順どおりに上書きされる(draftCount: Int) throws {
        let race = Race(); container.mainContext.insert(race)
        var input = BetInput()
        for number in 1 ... 2 {
            try input.commit(BetSelectionDraft(ticketType: ticketType("単勝"), selection: "\(number)"), replacing: nil)
        }
        input.save(editing: nil, race: race, in: container.mainContext)
        let bet = try #require(race.bets?.first)

        var edit = BetInput(bet: bet)
        #expect(edit.drafts.map(\.selection) == ["1", "2"])
        edit.drafts = (1 ... draftCount).map { BetSelectionDraft(ticketTypeName: "複勝", selection: "\($0 + 10)", unitPrice: 200) }
        edit.payoutAmount = 340
        edit.save(editing: bet, race: race, in: container.mainContext)
        try container.mainContext.save()

        let selections = try container.mainContext.fetch(FetchDescriptor<BetSelection>(sortBy: [SortDescriptor(\.sortIndex)]))
        #expect(selections.map(\.selection) == (1 ... draftCount).map { "\($0 + 10)" })
        #expect(selections.allSatisfy { $0.ticketTypeName == "複勝" && $0.ticketType == nil })
        #expect(bet.purchaseAmount == 200 * draftCount)
        #expect(bet.payoutAmount == 340)
        #expect(race.bets?.count == 1)
    }
}
