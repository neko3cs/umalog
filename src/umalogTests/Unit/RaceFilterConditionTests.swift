//
//  RaceFilterConditionTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import Testing
@testable import umalog

/// 絞り込み条件の設定と、条件が有効かどうか。競馬場の条件と絞り込みの結果は `レース絞り込みTest` で確かめる。
@MainActor
struct 絞り込み条件Test {
    @Test func 条件を何も設定しない絞り込みは有効でない() {
        #expect(RaceFilter().isActive == false)
    }

    @Test(arguments: ["区分", "グレード", "開始日", "終了日"])
    func `どれか 1 つの条件を設定すると絞り込みが有効になる`(condition: String) {
        var f = RaceFilter()
        switch condition {
        case "区分": f.category = "central"
        case "グレード": f.grades = [.g1]
        case "開始日": f.dateFrom = Date()
        default: f.dateTo = Date()
        }
        #expect(f.isActive)
    }

    @Test func `グレードを選ぶと条件に加わりもう一度選ぶと外れる`() {
        var f = RaceFilter()
        f.toggleGrade(.g1)
        f.toggleGrade(.g3)
        #expect(f.grades == [.g1, .g3])
        f.toggleGrade(.g1)
        #expect(f.grades == [.g3])
        f.toggleGrade(.g3)
        #expect(f.isActive == false)
    }
}
