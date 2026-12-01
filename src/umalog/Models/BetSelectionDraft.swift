//
//  BetSelectionDraft.swift
//  umalog
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import SwiftData

/// 買い方の種類。rawValue はセグメントピッカーの表示名。
enum BetStyle: String, CaseIterable {
    /// 通常（馬番を個別に指定）
    case normal = "通常"
    /// ボックス買い
    case box = "ボックス"
    /// フォーメーション買い
    case formation = "フォーメーション"
    /// 流し買い
    case nagashi = "流し"
}

/// 流し買いで軸を置く着順の指定。着順を区別する券種（馬単・三連単）でのみ使う。
struct NagashiPlacement: Hashable {
    /// 軸の着順（1 始まり）。マルチの場合は空。
    var positions: [Int]
    /// マルチ指定かどうか。
    var isMulti: Bool = false

    /// 軸を 1 着から順に置く既定の指定。
    /// - Parameter axisCount: 軸の頭数。
    /// - Returns: 既定の着順指定。
    static func leading(axisCount: Int) -> NagashiPlacement {
        NagashiPlacement(positions: Array(1 ... max(1, axisCount)))
    }

    /// 頭数・軸の頭数に対して選べる全ての指定（着順の組合せ + マルチ）。
    /// - Parameters:
    ///   - horseCount: 1 点あたりの頭数。
    ///   - axisCount: 軸の頭数。
    /// - Returns: 選択肢の一覧。
    static func options(horseCount: Int, axisCount: Int) -> [NagashiPlacement] {
        let positions: [[Int]] = axisCount >= 2
            ? (1 ... horseCount).flatMap { first in
                (1 ... horseCount).filter { $0 > first }.map { [first, $0] }
            }
            : (1 ... horseCount).map { [$0] }
        return positions.map { NagashiPlacement(positions: $0) } + [NagashiPlacement(positions: [], isMulti: true)]
    }

    /// セグメントピッカーの表示名（例: 「1着」「1・3着」「マルチ」）。
    var label: String {
        isMulti ? "マルチ" : positions.map { "\($0)" }.joined(separator: "・") + "着"
    }
}

/// 買い目フォームの編集用ドラフト。保存確定まで SwiftData モデルに触れないための値型。
struct BetSelectionDraft: Identifiable {
    /// ドラフトの識別子。編集時の差し替え先特定に使う。
    var id: UUID = .init()
    /// 選択した券種。旧カスタム券種で登録された買い目では nil。
    var ticketType: TicketType?
    /// 券種名。`ticketType` が nil のとき（旧カスタム券種）の表示・計算に使う。
    var ticketTypeName: String = ""
    /// 買い目文字列。
    var selection: String = ""
    /// 1 口あたりの金額（円）。
    var unitPrice: Int = 100

    /// 値を指定してドラフトを作る。
    /// - Parameters:
    ///   - ticketType: 選択した券種。旧カスタム券種なら nil。
    ///   - ticketTypeName: 券種名。
    ///   - selection: 買い目文字列。
    ///   - unitPrice: 1 口あたりの金額（円）。
    init(ticketType: TicketType? = nil, ticketTypeName: String = "", selection: String = "", unitPrice: Int = 100) {
        self.ticketType = ticketType
        self.ticketTypeName = ticketTypeName
        self.selection = selection
        self.unitPrice = unitPrice
    }

    /// 保存済みの買い目からドラフトを作る。
    /// - Parameter selection: 写し取る買い目。
    init(from selection: BetSelection) {
        ticketType = selection.ticketType
        ticketTypeName = selection.ticketTypeName
        self.selection = selection.selection
        unitPrice = selection.unitPrice
    }

    /// 表示用の券種名。券種があればその名前、なければ保存済みの券種名を返す。
    var displayTicketTypeName: String {
        ticketType?.name ?? ticketTypeName
    }

    /// 買い目と券種から算出した組合せ点数（最低 1）。
    var combinationCount: Int {
        max(1, Bet.combinationCount(selection: selection, ticketTypeName: displayTicketTypeName))
    }

    /// この買い目の購入額（単価 × 組合せ点数）。
    var purchaseAmount: Int {
        unitPrice * combinationCount
    }
}

// MARK: - BetInput

/// 馬券フォームの入力。複数の買い目ドラフトと払戻額をまとめ、保存の確定まで SwiftData モデルに触れない。
struct BetInput {
    /// 編集中の買い目ドラフト（並び順どおり）。
    var drafts: [BetSelectionDraft] = []
    /// 入力中の払戻額（円）。0 は未入力。
    var payoutAmount: Int = 0

    /// 空の入力を作る（新規追加）。
    init() {}

    /// 保存済みの馬券から入力を作る（編集）。買い目は並び順どおりに読み込む。
    /// - Parameter bet: 編集する馬券。
    init(bet: Bet) {
        payoutAmount = bet.payoutAmount
        drafts = (bet.selections ?? []).sorted { $0.sortIndex < $1.sortIndex }.map { BetSelectionDraft(from: $0) }
    }

    /// 全買い目ドラフトの購入額合計。
    var totalPurchase: Int {
        drafts.reduce(0) { $0 + $1.purchaseAmount }
    }

    /// 保存できるかどうか。買い目が 1 件以上あり、購入額合計が正のときだけ保存できる。
    var canSave: Bool {
        !drafts.isEmpty && totalPurchase > 0
    }

    /// 買い目入力シートで確定したドラフトを反映する。編集対象があれば同じ位置で置き換え、なければ末尾に加える。
    /// - Parameters:
    ///   - draft: 確定したドラフト。
    ///   - editingId: 編集していたドラフトの ID。新規追加なら nil。
    mutating func commit(_ draft: BetSelectionDraft, replacing editingId: UUID?) {
        if let editingId, let idx = drafts.firstIndex(where: { $0.id == editingId }) {
            var updated = draft
            updated.id = editingId
            drafts[idx] = updated
        } else {
            drafts.append(draft)
        }
    }

    /// 入力を保存する。編集なら既存の馬券を更新し、新規なら馬券と買い目を挿入する。
    /// - Parameters:
    ///   - bet: 編集する馬券。新規追加なら nil。
    ///   - race: 馬券を追加するレース。
    ///   - context: 保存先の ModelContext。
    func save(editing bet: Bet?, race: Race, in context: ModelContext) {
        guard let bet else {
            let newBet = Bet(
                race: race,
                purchaseAmount: totalPurchase,
                payoutAmount: payoutAmount,
                sortIndex: (race.bets ?? []).count,
            )
            context.insert(newBet)
            for (idx, draft) in drafts.enumerated() {
                context.insert(selection(of: draft, bet: newBet, sortIndex: idx))
            }
            // 自動保存を待つと、追加した馬券が詳細画面に出たあとで一時 ID が恒久 ID に変わり、行が作り直される。
            // 表示前に ID を確定させるため、ここで保存する（Issue #55）
            try? context.save()
            return
        }
        bet.payoutAmount = payoutAmount
        bet.purchaseAmount = totalPurchase
        let existing = (bet.selections ?? []).sorted { $0.sortIndex < $1.sortIndex }
        // 既存レコードをインプレース更新する。短時間の insert/delete の連続は SwiftUI List の差分計算を崩すため
        for (idx, (sel, draft)) in zip(existing, drafts).enumerated() {
            sel.ticketType = draft.ticketType
            sel.ticketTypeName = draft.displayTicketTypeName
            sel.selection = draft.selection
            sel.unitPrice = draft.unitPrice
            sel.combinationCount = draft.combinationCount
            sel.sortIndex = idx
        }
        if drafts.count > existing.count {
            for idx in existing.count ..< drafts.count {
                context.insert(selection(of: drafts[idx], bet: bet, sortIndex: idx))
            }
            // 自動保存を待つと、追加した買い目が詳細画面に出たあとで一時 ID が恒久 ID に変わり、行が作り直される。
            // 表示前に ID を確定させるため、ここで保存する（既存レコードの上書きだけなら ID は変わらないので不要）（Issue #55）
            try? context.save()
        }
        existing.dropFirst(drafts.count).forEach { context.delete($0) }
    }

    /// ドラフトから保存する買い目を作る。
    /// - Parameters:
    ///   - draft: 元のドラフト。
    ///   - bet: 買い目の親馬券。
    ///   - sortIndex: 馬券内の並び順。
    /// - Returns: 挿入前の買い目。
    private func selection(of draft: BetSelectionDraft, bet: Bet, sortIndex: Int) -> BetSelection {
        BetSelection(
            bet: bet,
            ticketType: draft.ticketType,
            ticketTypeName: draft.displayTicketTypeName,
            selection: draft.selection,
            unitPrice: draft.unitPrice,
            combinationCount: draft.combinationCount,
            sortIndex: sortIndex,
        )
    }
}
