//
//  RaceInput.swift
//  umalog
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import SwiftData

/// レース入力フォームの入力。保存の確定までレースのモデルに触れない。
struct RaceInput {
    /// 開催日。
    var date: Date = .init()
    /// 競馬場。未選択なら nil。
    var venue: Venue?
    /// レース番号。
    var raceNumber: Int = 1
    /// レース名。
    var raceName: String = ""
    /// 距離（メートル）。
    var distance: Int = 1600
    /// トラック種別（`TrackType` の rawValue）。
    var trackType: String = "turf"
    /// 馬場状態。
    var trackCondition: String = "良"
    /// グレード（`RaceGrade` の rawValue）。
    var grade: String = ""
    /// 1 着の馬番。0 は未入力。他の着順と同じ馬番を選んだ場合はそちらを未入力に戻す。
    var firstPlaceHorseNumber: Int = 0 {
        didSet { clearDuplicateFinish(horseNumber: firstPlaceHorseNumber, exceptPosition: 1) }
    }

    /// 2 着の馬番。0 は未入力。他の着順と同じ馬番を選んだ場合はそちらを未入力に戻す。
    var secondPlaceHorseNumber: Int = 0 {
        didSet { clearDuplicateFinish(horseNumber: secondPlaceHorseNumber, exceptPosition: 2) }
    }

    /// 3 着の馬番。0 は未入力。他の着順と同じ馬番を選んだ場合はそちらを未入力に戻す。
    var thirdPlaceHorseNumber: Int = 0 {
        didSet { clearDuplicateFinish(horseNumber: thirdPlaceHorseNumber, exceptPosition: 3) }
    }

    /// 初期値の入力を作る（新規追加）。
    init() {}

    /// 保存済みのレースから入力を作る（編集）。
    /// - Parameter race: 編集するレース。
    init(race: Race) {
        date = race.date
        venue = race.venue
        raceNumber = race.raceNumber
        raceName = race.raceName
        distance = race.distance
        trackType = race.trackType
        trackCondition = race.trackCondition
        grade = race.grade
        firstPlaceHorseNumber = race.firstPlaceHorseNumber
        secondPlaceHorseNumber = race.secondPlaceHorseNumber
        thirdPlaceHorseNumber = race.thirdPlaceHorseNumber
    }

    /// 保存する区分。競馬場の区分に従い、競馬場が未選択なら編集前の区分（新規なら中央）のままにする。
    /// - Parameter original: 編集前のレース。新規追加なら nil。
    /// - Returns: 保存する区分。
    func category(editing original: Race?) -> RaceCategory {
        if let venue {
            return RaceCategory(rawValue: venue.category) ?? .central
        }
        return original?.categoryValue ?? .central
    }

    /// 入力を保存する。編集なら既存のレースを更新し、新規ならレースを挿入する。
    /// - Parameters:
    ///   - race: 編集するレース。新規追加なら nil。
    ///   - context: 保存先の ModelContext。
    func save(editing race: Race?, in context: ModelContext) {
        let category = category(editing: race).rawValue
        guard let race else {
            context.insert(Race(
                date: date, venue: venue, raceNumber: raceNumber,
                raceName: raceName, distance: distance, trackType: trackType,
                trackCondition: trackCondition, category: category, grade: grade,
            ))
            // 自動保存を待つと、追加したレースがレース一覧に出たあとで一時 ID が恒久 ID に変わり、行が作り直される。
            // 表示前に ID を確定させるため、ここで保存する（Issue #55）
            try? context.save()
            return
        }
        race.date = date
        race.venue = venue
        race.raceNumber = raceNumber
        race.raceName = raceName
        race.distance = distance
        race.trackType = trackType
        race.trackCondition = trackCondition
        race.category = category
        race.grade = grade
        race.setFinishHorseNumber(firstPlaceHorseNumber, forPosition: 1)
        race.setFinishHorseNumber(secondPlaceHorseNumber, forPosition: 2)
        race.setFinishHorseNumber(thirdPlaceHorseNumber, forPosition: 3)
    }

    /// 指定した着順以外に同じ馬番が選ばれていれば未入力（0）に戻す。
    /// - Parameters:
    ///   - horseNumber: 新しく設定された馬番。0 は未入力のため何もしない。
    ///   - position: 変更した着順（1〜3）。
    private mutating func clearDuplicateFinish(horseNumber: Int, exceptPosition position: Int) {
        guard horseNumber > 0 else { return }
        if position != 1, firstPlaceHorseNumber == horseNumber {
            firstPlaceHorseNumber = 0
        }
        if position != 2, secondPlaceHorseNumber == horseNumber {
            secondPlaceHorseNumber = 0
        }
        if position != 3, thirdPlaceHorseNumber == horseNumber {
            thirdPlaceHorseNumber = 0
        }
    }
}
