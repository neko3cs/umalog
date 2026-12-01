//
//  FormInputTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Testing
@testable import umalog

/// 出走馬・馬券の入力フォームの、保存前の入力の扱い。保存は `入力フォームの保存Test` で確かめる。
@MainActor
struct 入力フォームTest {
    // MARK: - 出走馬

    @Test func 馬名が空の出走馬は保存できない() {
        var input = EntryInput()
        #expect(!input.canSave)
        input.horseName = "ウマ"
        #expect(input.canSave)
    }

    @Test func `予想印は 1 つだけ付き同じ印をもう一度選ぶと外れる`() {
        var input = EntryInput()
        input.toggleMark(.honmei)
        input.toggleMark(.taikou)
        #expect(input.mark == .taikou)
        input.toggleMark(.taikou)
        #expect(input.mark == nil)
    }

    @Test(arguments: [
        ("ルメ", ["ルメール", "ルメール", "C.ルメール", "ルメ", "", "武豊"], ["C.ルメール", "ルメール"]),
        ("", ["ルメール"], []),
        ("該当なし", ["ルメール"], []),
    ])
    func `入力候補は部分一致する名前を重複なく並べ入力と同じ名前と空の名前は除く`(
        text: String, candidates: [String], expected: [String],
    ) {
        #expect(EntryInput.suggestions(for: text, from: candidates) == expected)
    }

    @Test func 騎手名と調教師名は過去の入力がなくてもプリセットから候補が出る() {
        #expect(EntryInput.suggestions(for: "ルメ", from: jockeyPresets).contains("C.ルメール"))
        #expect(EntryInput.suggestions(for: "国枝", from: trainerPresets).contains("国枝栄"))
    }

    // MARK: - 馬券

    @Test func `買い目がないか購入額の合計が 0 の馬券は保存できない`() {
        var input = BetInput()
        #expect(!input.canSave)
        input.commit(BetSelectionDraft(ticketTypeName: "単勝", selection: "1", unitPrice: 0), replacing: nil)
        #expect(!input.canSave)
        input.commit(BetSelectionDraft(ticketTypeName: "馬連", selection: "1,2,3[BOX]", unitPrice: 100), replacing: nil)
        #expect(input.totalPurchase == 300)
        #expect(input.canSave)
    }

    @Test func 編集した買い目は同じ位置で置き換わり新しい買い目は末尾に加わる() {
        var input = BetInput()
        input.commit(BetSelectionDraft(ticketTypeName: "単勝", selection: "1"), replacing: nil)
        input.commit(BetSelectionDraft(ticketTypeName: "単勝", selection: "2"), replacing: nil)
        let editedId = input.drafts[0].id

        input.commit(BetSelectionDraft(ticketTypeName: "複勝", selection: "5"), replacing: editedId)
        input.commit(BetSelectionDraft(ticketTypeName: "単勝", selection: "3"), replacing: nil)

        #expect(input.drafts.map(\.selection) == ["5", "2", "3"])
        #expect(input.drafts[0].id == editedId)
        #expect(input.drafts[0].displayTicketTypeName == "複勝")
    }
}
