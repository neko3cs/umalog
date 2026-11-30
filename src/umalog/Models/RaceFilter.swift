//
//  RaceFilter.swift
//  umalog
//
//  Created by neko3cs on 2026/06/30.
//

import Foundation
import SwiftData

/// レース一覧フィルター条件を保持する値型。
struct RaceFilter: Equatable {
    /// 選択した競馬場の永続ID。空なら全競馬場を対象とする。
    var venueIDs: Set<PersistentIdentifier> = []
    /// 区分フィルター。nil なら全区分。`RaceCategory` の rawValue。
    var category: String?
    /// 選択グレード。空なら全グレードを対象とする。
    var grades: Set<RaceGrade> = []
    /// 絞り込み開始日。nil なら下限なし。
    var dateFrom: Date?
    /// 絞り込み終了日。nil なら上限なし。
    var dateTo: Date?

    /// いずれかの条件が設定されているか。
    var isActive: Bool {
        !venueIDs.isEmpty || category != nil || !grades.isEmpty || dateFrom != nil || dateTo != nil
    }

    /// 競馬場の選択を切り替える。選択済みなら外し、未選択なら加える。
    /// - Parameter venueID: 切り替える競馬場の永続 ID。
    mutating func toggleVenue(_ venueID: PersistentIdentifier) {
        if venueIDs.contains(venueID) {
            venueIDs.remove(venueID)
        } else {
            venueIDs.insert(venueID)
        }
    }

    /// グレードの選択を切り替える。選択済みなら外し、未選択なら加える。
    /// - Parameter grade: 切り替えるグレード。
    mutating func toggleGrade(_ grade: RaceGrade) {
        if grades.contains(grade) {
            grades.remove(grade)
        } else {
            grades.insert(grade)
        }
    }

    /// レース配列にフィルターを適用した結果を返す。
    /// - Parameter races: フィルター適用前のレース配列。
    /// - Returns: 全条件を満たすレースのみからなる配列。
    func apply(to races: [Race]) -> [Race] {
        races.filter { matchesVenue($0) && matchesCategory($0) && matchesGrade($0) && matchesDateRange($0) }
    }

    /// 競馬場条件に合致するか。venueIDs が空なら常に true。
    /// - Parameter race: 評価対象のレース。
    private func matchesVenue(_ race: Race) -> Bool {
        guard !venueIDs.isEmpty else { return true }
        guard let venue = race.venue else { return false }
        return venueIDs.contains(venue.persistentModelID)
    }

    /// 区分条件に合致するか。category が nil なら常に true。
    /// - Parameter race: 評価対象のレース。
    private func matchesCategory(_ race: Race) -> Bool {
        guard let category else { return true }
        return race.category == category
    }

    /// グレード条件に合致するか。grades が空なら常に true。
    /// - Parameter race: 評価対象のレース。
    private func matchesGrade(_ race: Race) -> Bool {
        guard !grades.isEmpty else { return true }
        return grades.contains(RaceGrade(rawValue: race.grade) ?? .unspecified)
    }

    /// 日付範囲条件に合致するか。dateFrom/dateTo が nil の端は制限なし。
    /// - Parameter race: 評価対象のレース。
    private func matchesDateRange(_ race: Race) -> Bool {
        let cal = Calendar.current
        if let from = dateFrom, race.date < cal.startOfDay(for: from) {
            return false
        }
        if let to = dateTo {
            guard let nextDay = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: to)) else { return true }
            if race.date >= nextDay {
                return false
            }
        }
        return true
    }
}
