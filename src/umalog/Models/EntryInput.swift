//
//  EntryInput.swift
//  umalog
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import SwiftData

/// 出走馬入力フォームの入力。保存の確定まで出走馬のモデルに触れない。
struct EntryInput {
    /// 馬番。
    var horseNumber: Int = 1
    /// 馬名。
    var horseName: String = ""
    /// 騎手名。
    var jockeyName: String = ""
    /// 調教師名。
    var trainerName: String = ""
    /// 予想印。印なしなら nil。
    var mark: PredictionMark?
    /// 着順。未確定なら nil。
    var finishPosition: Int?

    /// 初期値の入力を作る。
    init() {}

    /// 新しく追加する出走馬の入力を作る。馬番はレースの既存の出走馬の最大馬番 + 1 にする。
    /// - Parameter race: 出走馬を追加するレース。
    init(nextIn race: Race) {
        horseNumber = ((race.entries ?? []).map(\.horseNumber).max() ?? 0) + 1
    }

    /// 保存済みの出走馬から入力を作る（編集）。
    /// - Parameter entry: 編集する出走馬。
    init(entry: RaceEntry) {
        horseNumber = entry.horseNumber
        horseName = entry.horseName
        jockeyName = entry.jockeyName
        trainerName = entry.trainerName
        mark = entry.mark
        finishPosition = entry.finishPosition
    }

    /// 保存できるかどうか。馬名が必須。
    var canSave: Bool {
        !horseName.isEmpty
    }

    /// 予想印を付け替える。付いている印をもう一度選ぶと外す。
    /// - Parameter selected: 選んだ印。
    mutating func toggleMark(_ selected: PredictionMark) {
        mark = mark == selected ? nil : selected
    }

    /// 入力を保存する。編集なら既存の出走馬を更新し、新規なら出走馬を挿入する。
    /// - Parameters:
    ///   - entry: 編集する出走馬。新規追加なら nil。
    ///   - race: 出走馬を追加するレース。
    ///   - context: 保存先の ModelContext。
    func save(editing entry: RaceEntry?, race: Race, in context: ModelContext) {
        guard let entry else {
            context.insert(RaceEntry(
                race: race, horseNumber: horseNumber, horseName: horseName,
                jockeyName: jockeyName, trainerName: trainerName,
                predictionMark: mark?.rawValue,
                finishPosition: finishPosition,
                sortIndex: (race.entries ?? []).count,
            ))
            // 自動保存を待つと、追加した出走馬が詳細画面に出たあとで一時 ID が恒久 ID に変わり、行が作り直される。
            // 表示前に ID を確定させるため、ここで保存する（Issue #55）
            try? context.save()
            return
        }
        entry.horseNumber = horseNumber
        entry.horseName = horseName
        entry.jockeyName = jockeyName
        entry.trainerName = trainerName
        entry.mark = mark
        entry.finishPosition = finishPosition
    }

    /// 入力中の名前に部分一致する候補を返す。入力と同じ名前と空の名前は除く。
    /// - Parameters:
    ///   - text: 入力中の名前。空なら候補を出さない。
    ///   - candidates: 候補の元になる名前（過去の入力やプリセット）。
    /// - Returns: 重複を除いて並べた候補。
    static func suggestions(for text: String, from candidates: some Sequence<String>) -> [String] {
        guard !text.isEmpty else { return [] }
        return Set(candidates)
            .filter { !$0.isEmpty && $0 != text && $0.localizedStandardContains(text) }
            .sorted()
    }
}
