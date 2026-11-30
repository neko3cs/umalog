//
//  RaceListOrderTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import SwiftData
import Testing
@testable import umalog

/// レース一覧の並び順。開催日で並べ、同じ開催日の中はレース番号の昇順にする。
@MainActor
struct レース一覧の並び順Test {
    let container: ModelContainer
    private let calendar = Calendar(identifier: .gregorian)

    init() throws {
        container = try InMemoryStore.makeContainer()
    }

    /// 指定日・レース番号のレースを保存する。
    /// - Parameters:
    ///   - day: 2026 年 6 月の日。
    ///   - hour: 時。
    ///   - raceNumber: レース番号。
    /// - Returns: 保存したレース。
    private func race(day: Int, hour: Int = 12, raceNumber: Int) -> Race {
        let date = calendar.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour)) ?? Date()
        let race = Race(date: date, raceNumber: raceNumber)
        container.mainContext.insert(race)
        return race
    }

    @Test(arguments: [false, true])
    func 開催日ごとに区切って開催日順に並べ同じ日はレース番号の昇順にする(ascending: Bool) {
        let day1Late = race(day: 1, hour: 9, raceNumber: 11)
        let day1Early = race(day: 1, hour: 16, raceNumber: 2)
        let day3 = race(day: 3, raceNumber: 5)

        let sections = RaceListOrder.sections(of: [day1Late, day3, day1Early], ascending: ascending, calendar: calendar)

        let days = sections.map { calendar.component(.day, from: $0.date) }
        #expect(days == (ascending ? [1, 3] : [3, 1]))
        let day1 = sections.first { calendar.component(.day, from: $0.date) == 1 }
        #expect(day1?.races.map(\.raceNumber) == [2, 11])
        #expect(sections.allSatisfy { $0.date == calendar.startOfDay(for: $0.date) })
    }

    @Test func レースがなければ区切りもない() {
        #expect(RaceListOrder.sections(of: [], ascending: false).isEmpty)
    }
}
