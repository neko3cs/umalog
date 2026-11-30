//
//  RaceJSONParseTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import Testing
@testable import umalog

/// 貼り付けたテキストの解析と検証、AI 向けプロンプト。既存の記録との照合と保存は `JSON取り込みTest` で確かめる。
@MainActor
struct JSON解析Test {
    /// 取り込みエラーの原因のパスを返す。
    /// - Parameter text: 取り込むテキスト。
    /// - Returns: 原因のパスの一覧。エラーにならなければ空。
    private func issuePaths(_ text: String) -> [String] {
        do {
            _ = try RaceJSONImporter.parse(text)
            return []
        } catch let error as RaceImportError {
            return error.issues.map(\.path)
        } catch {
            return ["unexpected"]
        }
    }

    // MARK: - 解析

    @Test func `スキーマに沿った JSON を解析できる`() throws {
        let data = try RaceJSONImporter.parse(RaceJSONFixture.json())
        #expect(data.venueName == "東京")
        #expect(data.raceNumber == 11)
        #expect(data.grade == .g1)
        #expect(data.entries.map(\.mark) == [.honmei, .taikou])
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour], from: data.date)
        #expect(components.year == 2026 && components.month == 10 && components.day == 25 && components.hour == 0)
    }

    @Test func コードフェンスと前後の説明文が付いていても解析できる() throws {
        let text = "予想はこちらです。\n```json\n\(RaceJSONFixture.json())\n```\n以上です。"
        #expect(try RaceJSONImporter.parse(text).raceName == "天皇賞（秋）")
    }

    @Test func 入力で全角の引用符に変わっていても解析できる() throws {
        let text = RaceJSONFixture.json().replacingOccurrences(of: "\"schemaVersion\"", with: "\u{201C}schemaVersion\u{201D}")
        #expect(try RaceJSONImporter.parse(text).raceNumber == 11)
    }

    @Test func 印が空文字の出走馬は印なしになる() throws {
        let data = try RaceJSONImporter.parse(RaceJSONFixture.json(entries: [RaceJSONFixture.entryObject(1, "ウマA")]))
        #expect(data.entries.first?.mark == nil)
    }

    @Test func グレードが空文字なら未選択になる() throws {
        let data = try RaceJSONImporter.parse(RaceJSONFixture.json(race: { $0["grade"] = "" }))
        #expect(data.grade == .unspecified)
    }

    // MARK: - 解析エラー

    @Test func `JSON が含まれないテキストはエラーになる`() {
        #expect(issuePaths("予想できませんでした") == ["(JSON)"])
    }

    @Test func `JSON の構文エラーはエラーになる`() {
        #expect(issuePaths("{ \"schemaVersion\": 1, ") == ["(JSON)"])
        #expect(issuePaths("{ \"schemaVersion\": 1, \"race\": }") == ["(JSON)"])
    }

    @Test func フィールドを省略するとそのフィールドがエラーになる() {
        var entry = RaceJSONFixture.entryObject(2, "ウマB")
        entry.removeValue(forKey: "mark")
        #expect(issuePaths(RaceJSONFixture.json(entries: [RaceJSONFixture.entryObject(1, "ウマA"), entry])) == ["entries[1].mark"])
    }

    @Test func nullを指定するとそのフィールドがエラーになる() {
        #expect(issuePaths(RaceJSONFixture.json(race: { $0["raceName"] = NSNull() })) == ["race.raceName"])
    }

    @Test func 型が違うとそのフィールドがエラーになる() {
        #expect(issuePaths(RaceJSONFixture.json(race: { $0["raceNumber"] = "11" })) == ["race.raceNumber"])
    }

    @Test func `8 種類以外の印はエラーになる`() throws {
        let error = try #require(throws: RaceImportError.self) {
            try RaceJSONImporter.parse(RaceJSONFixture.json(entries: [RaceJSONFixture.entryObject(1, "ウマA", mark: "★")]))
        }
        #expect(error.issues.map(\.path) == ["entries[0].mark"])
        #expect(error.issues.first?.message.contains("◎ ○ ▲ △ ☆ 注 押 消") == true)
    }

    @Test func 存在しない競馬場はエラーになる() {
        #expect(issuePaths(RaceJSONFixture.json(race: { $0["venue"] = "東京競馬場" })) == ["race.venue"])
    }

    @Test(arguments: ["2026-13-01", "2026-1-5", "2026/10/25", ""])
    func 日付の形式が違うとエラーになる(date: String) {
        #expect(issuePaths(RaceJSONFixture.json(race: { $0["date"] = date })) == ["race.date"])
    }

    @Test func 対応していないスキーマのバージョンはエラーになる() {
        #expect(issuePaths(RaceJSONFixture.json(schemaVersion: 2)) == ["schemaVersion"])
    }

    @Test func 範囲外のレース番号と距離はエラーになる() {
        #expect(issuePaths(RaceJSONFixture.json(race: { $0["raceNumber"] = 13; $0["distance"] = 0 })) == ["race.raceNumber", "race.distance"])
    }

    @Test func 使えないトラック種別と馬場状態とグレードはエラーになる() {
        let paths = issuePaths(RaceJSONFixture.json(race: { $0["trackType"] = "芝"; $0["trackCondition"] = "稍"; $0["grade"] = "GI" }))
        #expect(paths == ["race.trackType", "race.trackCondition", "race.grade"])
    }

    @Test func 馬番の重複と空の馬名はエラーになる() {
        let paths = issuePaths(RaceJSONFixture.json(entries: [RaceJSONFixture.entryObject(1, "ウマA"), RaceJSONFixture.entryObject(1, "")]))
        #expect(paths == ["entries[1].horseNumber", "entries[1].horseName"])
    }

    @Test func 出走馬にない馬番や重複した着順はエラーになる() {
        let paths = issuePaths(RaceJSONFixture.json(race: {
            $0["firstPlaceHorseNumber"] = 1; $0["secondPlaceHorseNumber"] = 1; $0["thirdPlaceHorseNumber"] = 9
        }))
        #expect(paths == ["race.secondPlaceHorseNumber", "race.thirdPlaceHorseNumber"])
    }

    @Test func `AI に渡すエラー文に原因のフィールドがすべて含まれる`() throws {
        let error = try #require(throws: RaceImportError.self) {
            try RaceJSONImporter.parse(RaceJSONFixture.json(race: { $0["venue"] = "どこか" }, entries: [RaceJSONFixture.entryObject(1, "ウマA", mark: "X")]))
        }
        #expect(error.reportForAI.contains("- race.venue:"))
        #expect(error.reportForAI.contains("- entries[0].mark:"))
        #expect(error.reportForAI.contains("JSON だけを出力し直してください"))
    }

    // MARK: - プロンプト

    /// JSON Schema を辞書として読み込む。
    /// - Returns: JSON Schema のルート。
    private func schemaObject() throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: Data(RaceJSONImporter.jsonSchema.utf8))
        return try #require(object as? [String: Any])
    }

    /// JSON Schema の中の、パスで指定したオブジェクトを返す。
    /// - Parameters:
    ///   - root: 探索を始めるオブジェクト。
    ///   - keys: たどるキー。
    /// - Returns: 見つかったオブジェクト。
    private func object(_ root: [String: Any], _ keys: String...) throws -> [String: Any] {
        try keys.reduce(root) { current, key in try #require(current[key] as? [String: Any]) }
    }

    @Test func `AI 向けプロンプトに出力のルールと JSON Schema と出力例が含まれる`() {
        let prompt = RaceJSONImporter.promptForAI
        #expect(prompt.contains("JSON だけを出力"))
        #expect(prompt.contains("含まれない馬番の出走馬はアプリから削除されます"))
        #expect(prompt.contains(RaceJSONImporter.jsonSchema))
        #expect(prompt.contains(RaceJSONImporter.exampleJSON))
    }

    @Test func `JSON Schema の選択肢がアプリの定義と一致する`() throws {
        let race = try object(schemaObject(), "properties", "race", "properties")
        #expect(try object(race, "venue")["enum"] as? [String] == venuePresets.map(\.name))
        #expect(try object(race, "trackCondition")["enum"] as? [String] == Race.trackConditions)
        #expect(try object(race, "grade")["enum"] as? [String] == RaceGrade.allCases.map(\.rawValue))
        let entry = try object(schemaObject(), "properties", "entries", "items", "properties")
        #expect(try object(entry, "mark")["enum"] as? [String] == PredictionMark.allCases.map(\.rawValue) + [""])
        #expect(try object(schemaObject(), "properties", "schemaVersion")["const"] as? Int == 1)
    }

    @Test func `JSON Schema の必須フィールドが出力例のフィールドと一致する`() throws {
        let example = try #require(try JSONSerialization.jsonObject(with: Data(RaceJSONImporter.exampleJSON.utf8)) as? [String: Any])
        let exampleRace = try #require(example["race"] as? [String: Any])
        let exampleEntry = try #require((example["entries"] as? [[String: Any]])?.first)
        let schema = try schemaObject()
        #expect(Set(schema["required"] as? [String] ?? []) == Set(example.keys))
        #expect(try Set(object(schema, "properties", "race")["required"] as? [String] ?? []) == Set(exampleRace.keys))
        #expect(try Set(object(schema, "properties", "entries", "items")["required"] as? [String] ?? []) == Set(exampleEntry.keys))
    }

    @Test func `出力例の JSON はそのまま取り込める`() throws {
        let data = try RaceJSONImporter.parse(RaceJSONImporter.exampleJSON)
        #expect(data.raceName == "天皇賞（秋）")
    }
}
