//
//  VenuePresetTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Testing
@testable import umalog

/// アプリが定める競馬場の一覧。マスタへの投入は `競馬場Test` で確かめる。
@MainActor
struct 競馬場一覧Test {
    @Test func `中央 10 場と地方 15 場と海外 24 場を扱う`() {
        #expect(venuePresets.count(where: { $0.category == .central }) == 10)
        #expect(venuePresets.count(where: { $0.category == .local }) == 15)
        #expect(venuePresets.count(where: { $0.category == .overseas }) == 24)
    }

    @Test func 競馬場名に重複がない() {
        #expect(Set(venuePresets.map(\.name)).count == venuePresets.count)
    }

    @Test(arguments: [
        ("東京", RaceCategory.central), ("帯広", .local), ("大井", .local),
        ("パリロンシャン", .overseas), ("シャティン", .overseas), ("メイダン", .overseas),
    ])
    func 競馬場ごとに区分が決まっている(name: String, category: RaceCategory) {
        #expect(venuePresets.first { $0.name == name }?.category == category)
    }
}
