//
//  FileFormatTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import Testing
@testable import umalog

/// CSV とメモファイル名に書く値の書式。書き出しと取り込みの往復は `CSVエクスポーターTest` で確かめる。
@MainActor
struct ファイル書式Test {
    @Test(arguments: [(0, ""), (1, "1"), (18, "18")])
    func `horseNumberString は未入力の 0 を空文字に、馬番を数字の文字列にする`(number: Int, expected: String) {
        #expect(CSVExporter.horseNumberString(number) == expected)
    }

    @Test(arguments: [("a,b", "\"a,b\""), ("a\"b", "\"a\"\"b\""), ("a\nb", "\"a\nb\"")])
    func `カンマやダブルクォートや改行を含む文字列はクォートされ中のダブルクォートは二重になる`(value: String, expected: String) {
        #expect(CSVExporter.escape(value) == expected)
    }

    @Test func 日付がスラッシュ区切り形式でフォーマットされる() throws {
        let calendar = Calendar(identifier: .gregorian)
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 13)))
        #expect(CSVExporter.formatDate(date) == "2026/06/13")
    }

    @Test func ファイル名用日付がコンパクト形式でフォーマットされる() throws {
        let calendar = Calendar(identifier: .gregorian)
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 13)))
        #expect(CSVExporter.formatFilenameDate(date) == "20260613")
    }

    @Test func 日本語短縮日付文字列がスラッシュ区切り形式になる() throws {
        let calendar = Calendar(identifier: .gregorian)
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 13)))
        #expect(date.japaneseShortDateString == "2026/06/13")
    }

    @Test func メモファイル名に競馬場とレース番号が含まれる() throws {
        let date = try #require(Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 6, day: 13)))
        let name = ZipExporter.memoBaseName(date: date, venueName: "東京", raceNumber: 11, raceName: "天皇賞")
        #expect(name == "20260613_東京_R11_天皇賞")
    }

    @Test func メモファイル名の禁止文字がアンダースコアに置換される() {
        #expect(ZipExporter.sanitizeForFilename("A/B:C\\D") == "A_B_C_D")
    }

    @Test(arguments: [
        ("", "天皇賞", "20260613_R11_天皇賞"),
        ("東京", "", "20260613_東京_R11"),
        ("", "", "20260613_R11"),
    ])
    func メモファイル名は空の競馬場とレース名を省く(venueName: String, raceName: String, expected: String) throws {
        let date = try #require(Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 6, day: 13)))
        #expect(ZipExporter.memoBaseName(date: date, venueName: venueName, raceNumber: 11, raceName: raceName) == expected)
    }
}
