//
//  RaceListOrder.swift
//  umalog
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation

/// レース一覧の開催日ごとの区切り。
struct RaceDaySection {
    /// 開催日（その日の 0 時）。
    let date: Date
    /// その日のレース（レース番号の昇順）。
    let races: [Race]
}

/// レース一覧の並び順。開催日で並べ、同じ開催日の中はレース番号の昇順にする。
enum RaceListOrder {
    /// レースを開催日ごとに区切って並べる。
    /// - Parameters:
    ///   - races: 並べるレース（絞り込み後）。
    ///   - ascending: true なら開催日の古い順、false なら新しい順。
    ///   - calendar: 開催日を日単位にまとめるカレンダー。
    /// - Returns: 開催日順の区切り。各区切りのレースはレース番号の昇順。
    static func sections(of races: [Race], ascending: Bool, calendar: Calendar = .current) -> [RaceDaySection] {
        Dictionary(grouping: races) { calendar.startOfDay(for: $0.date) }
            .sorted { ascending ? $0.key < $1.key : $0.key > $1.key }
            .map { date, dayRaces in
                RaceDaySection(date: date, races: dayRaces.sorted { $0.raceNumber < $1.raceNumber })
            }
    }
}
