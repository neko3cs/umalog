//
//  RaceJSONFixture.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation

/// レース取り込みのテストに使う JSON。
enum RaceJSONFixture {
    /// テスト用のレース部分を返す。
    /// - Returns: スキーマに沿ったレースの辞書。
    static func raceObject() -> [String: Any] {
        [
            "date": "2026-10-25", "venue": "東京", "raceNumber": 11, "raceName": "天皇賞（秋）",
            "distance": 2000, "trackType": "turf", "trackCondition": "良", "grade": "G1",
            "firstPlaceHorseNumber": 0, "secondPlaceHorseNumber": 0, "thirdPlaceHorseNumber": 0,
        ]
    }

    /// テスト用の出走馬 1 頭分を返す。
    /// - Parameters:
    ///   - number: 馬番。
    ///   - name: 馬名。
    ///   - mark: 予想印。
    /// - Returns: スキーマに沿った出走馬の辞書。
    static func entryObject(_ number: Int, _ name: String, mark: String = "") -> [String: Any] {
        ["horseNumber": number, "horseName": name, "jockeyName": "騎手\(number)", "trainerName": "調教師\(number)", "mark": mark]
    }

    /// テスト用の JSON 文字列を作る。
    /// - Parameters:
    ///   - race: レース部分を書き換えるクロージャ。
    ///   - entries: 出走馬。
    ///   - schemaVersion: スキーマのバージョン。
    /// - Returns: JSON 文字列。
    static func json(
        race modify: (inout [String: Any]) -> Void = { _ in },
        entries: [[String: Any]] = [entryObject(1, "ウマA", mark: "◎"), entryObject(2, "ウマB", mark: "○")],
        schemaVersion: Int = 1,
    ) -> String {
        var race = raceObject()
        modify(&race)
        let root: [String: Any] = ["schemaVersion": schemaVersion, "race": race, "entries": entries]
        let data = (try? JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])) ?? Data()
        return String(bytes: data, encoding: .utf8) ?? ""
    }
}
