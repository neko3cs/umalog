//
//  Race.swift
//  umalog
//
//  Created by neko3cs on 2026/06/11.
//

import Foundation
import SwiftData

/// 1 開催レースを表す SwiftData モデル。出走馬（`RaceEntry`）と馬券（`Bet`）を子に持つ。
@Model
final class Race {
    /// 開催日。
    var date: Date = Date()
    /// 開催競馬場。未選択の場合は nil。
    var venue: Venue?
    /// レース番号（1〜12）。
    var raceNumber: Int = 1
    /// レース名。未入力の場合は空文字。
    var raceName: String = ""
    /// 距離（メートル）。
    var distance: Int = 1600
    /// トラック種別。"turf"（芝）または "dirt"（ダート）。
    var trackType: String = "turf"
    /// 馬場状態（良・稍重・重・不良）。
    var trackCondition: String = "良"
    /// 区分（`RaceCategory` の rawValue）。レース入力では競馬場の区分から決まる。
    var category: String = "central"
    /// レースのグレード識別子。空文字はグレード未選択を示す。
    var grade: String = ""
    /// Markdown 形式のメモ。
    var memo: String = ""
    /// 表示順。CloudKit 互換のため ordered relationship の代わりに使う。
    var sortIndex: Int = 0
    /// 出走馬の一覧。レース削除時にカスケード削除される。
    @Relationship(deleteRule: .cascade, inverse: \RaceEntry.race)
    var entries: [RaceEntry]?
    /// 馬券の一覧。レース削除時にカスケード削除される。
    @Relationship(deleteRule: .cascade, inverse: \Bet.race)
    var bets: [Bet]?

    /// レースを生成する。
    /// - Parameters:
    ///   - date: 開催日。
    ///   - venue: 開催競馬場。
    ///   - raceNumber: レース番号。
    ///   - raceName: レース名。
    ///   - distance: 距離（メートル）。
    ///   - trackType: トラック種別（"turf" / "dirt"）。
    ///   - trackCondition: 馬場状態。
    ///   - category: 区分（`RaceCategory` の rawValue）。
    ///   - grade: グレード識別子。
    ///   - memo: Markdown 形式のメモ。
    ///   - sortIndex: 表示順。
    init(
        date: Date = Date(),
        venue: Venue? = nil,
        raceNumber: Int = 1,
        raceName: String = "",
        distance: Int = 1600,
        trackType: String = "turf",
        trackCondition: String = "良",
        category: String = "central",
        grade: String = "",
        memo: String = "",
        sortIndex: Int = 0,
    ) {
        self.date = date
        self.venue = venue
        self.raceNumber = raceNumber
        self.raceName = raceName
        self.distance = distance
        self.trackType = trackType
        self.trackCondition = trackCondition
        self.category = category
        self.grade = grade
        self.memo = memo
        self.sortIndex = sortIndex
    }

    /// 1 着の馬番。出走馬の `finishPosition == 1` から導出する。未確定の場合は 0。
    var firstPlaceHorseNumber: Int {
        horseNumber(forFinishPosition: 1)
    }

    /// 2 着の馬番。出走馬の `finishPosition == 2` から導出する。未確定の場合は 0。
    var secondPlaceHorseNumber: Int {
        horseNumber(forFinishPosition: 2)
    }

    /// 3 着の馬番。出走馬の `finishPosition == 3` から導出する。未確定の場合は 0。
    var thirdPlaceHorseNumber: Int {
        horseNumber(forFinishPosition: 3)
    }

    /// 指定した着順の出走馬の馬番を返す。該当する出走馬がいない場合は 0。
    /// - Parameter position: 着順（1 以上）。
    /// - Returns: 該当馬の馬番。未確定または不正な着順なら 0。
    func horseNumber(forFinishPosition position: Int) -> Int {
        guard position > 0 else { return 0 }
        return (entries ?? []).first { $0.finishPosition == position }?.horseNumber ?? 0
    }

    /// 指定した着順の出走馬を設定する。元の該当馬の着順は解除し、`horseNumber` が 0 なら未確定にする。
    /// - Parameters:
    ///   - horseNumber: 設定する馬番（0 は未確定）。
    ///   - position: 対象の着順（1 以上）。
    func setFinishHorseNumber(_ horseNumber: Int, forPosition position: Int) {
        guard position > 0 else { return }
        for entry in entries ?? [] where entry.finishPosition == position {
            entry.finishPosition = nil
        }
        guard horseNumber > 0 else { return }
        if let target = (entries ?? []).first(where: { $0.horseNumber == horseNumber }) {
            target.finishPosition = position
        }
    }

    /// 指定馬番の着順を返す。
    /// - Note: 馬番 0 は「未入力」を意味するため常に nil を返す。
    /// - Parameter number: 判定対象の馬番。
    /// - Returns: 該当出走馬の着順。未確定または未登録の場合は nil。
    func finishPosition(forHorseNumber number: Int) -> Int? {
        guard number > 0 else { return nil }
        return (entries ?? []).first { $0.horseNumber == number }?.finishPosition
    }

    /// 馬場状態の選択肢。
    static let trackConditions = ["良", "稍重", "重", "不良"]

    /// トラック種別の列挙値。"turf" 以外はダートとして扱う。
    var trackTypeValue: TrackType {
        TrackType(storedValue: trackType)
    }

    /// 区分の列挙値。未知の値は地方として扱う。
    var categoryValue: RaceCategory {
        RaceCategory(rawValue: category) ?? .local
    }

    /// 全馬券の購入額合計。
    var totalPurchase: Int {
        (bets ?? []).reduce(0) { $0 + $1.purchaseAmount }
    }

    /// 全馬券の払戻額合計。未精算の馬券は 0 円として扱う。
    var totalPayout: Int {
        (bets ?? []).reduce(0) { $0 + $1.payoutAmount }
    }

    /// このレースの収支（払戻合計 − 購入合計）。
    var balance: Int {
        totalPayout - totalPurchase
    }

    /// 回収率（払戻合計 ÷ 購入合計）。購入がない場合は nil。
    var returnRate: Double? {
        guard totalPurchase > 0 else { return nil }
        return Double(totalPayout) / Double(totalPurchase)
    }
}

/// トラック種別を表す。rawValue はストレージ・取り込み JSON に使う文字列識別子。
enum TrackType: String, CaseIterable {
    /// 芝
    case turf
    /// ダート
    case dirt

    /// 保存値から列挙値を作る。"turf" 以外（未知の値を含む）はダートとして扱う。
    /// - Parameter storedValue: `Race.trackType` などに保存された文字列。
    init(storedValue: String) {
        self = TrackType(rawValue: storedValue) ?? .dirt
    }

    /// 入力・詳細画面・CSV で使う表示名。
    var displayName: String {
        switch self {
        case .turf: "芝"
        case .dirt: "ダート"
        }
    }

    /// レース一覧のバッジで使う短い表示名。
    var shortName: String {
        switch self {
        case .turf: "芝"
        case .dirt: "ダ"
        }
    }
}

/// レースの区分を表す。rawValue はストレージに使う文字列識別子。
enum RaceCategory: String, CaseIterable {
    /// 中央（JRA）
    case central
    /// 地方（NAR）
    case local
    /// 海外
    case overseas

    /// 入力・詳細画面で使う表示名。
    var displayName: String {
        switch self {
        case .central: "中央（JRA）"
        case .local: "地方（NAR）"
        case .overseas: "海外"
        }
    }

    /// 絞り込み・CSV で使う短い表示名。
    var shortName: String {
        switch self {
        case .central: "中央"
        case .local: "地方"
        case .overseas: "海外"
        }
    }
}

/// レースのグレードを表す。rawValue はストレージ・CSV に使う文字列識別子。
enum RaceGrade: String, CaseIterable {
    /// グレード未選択（空文字）。
    case unspecified = ""
    /// G1
    case g1 = "G1"
    /// G2
    case g2 = "G2"
    /// G3
    case g3 = "G3"
    /// リステッド競走
    case listed = "Listed"
    /// オープン特別競走
    case openSpecial = "OpenSpecial"
    /// 一般競走
    case general = "General"

    /// ピッカー・ラベルで使う表示名。
    var displayName: String {
        switch self {
        case .unspecified: "未選択"
        case .g1: "G1"
        case .g2: "G2"
        case .g3: "G3"
        case .listed: "リステッド"
        case .openSpecial: "オープン特別"
        case .general: "一般"
        }
    }
}
