//
//  RaceGradeTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Testing
@testable import umalog

/// グレードの保存値と表示名。
@MainActor
struct グレードTest {
    @Test(arguments: [
        ("", RaceGrade.unspecified, "未選択"),
        ("G1", .g1, "G1"),
        ("G2", .g2, "G2"),
        ("G3", .g3, "G3"),
        ("Listed", .listed, "リステッド"),
        ("OpenSpecial", .openSpecial, "オープン特別"),
        ("General", .general, "一般"),
    ])
    func 保存値からグレードが読み取れ表示名が決まっている(rawValue: String, grade: RaceGrade, displayName: String) {
        #expect(RaceGrade(rawValue: rawValue) == grade)
        #expect(grade.displayName == displayName)
    }

    @Test func グレードの保存値がグレードどうしで重複しない() {
        let rawValues = RaceGrade.allCases.map(\.rawValue)
        #expect(Set(rawValues).count == rawValues.count)
    }

    @Test(arguments: ["unknown", "g1"])
    func グレードの保存値でない文字列からはグレードが作られない(rawValue: String) {
        #expect(RaceGrade(rawValue: rawValue) == nil)
    }
}
