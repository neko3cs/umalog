//
//  SelectionInputTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Testing
@testable import umalog

/// 出走馬から馬番を選んで買い目を組み立てる入力。買い目文字列との相互変換と、選択の切り替え。
@MainActor
struct 買い目の馬番選択Test {
    // MARK: - 買い目文字列との相互変換

    @Test(arguments: [
        ("単勝", "3"),
        ("馬連", "1-2"),
        ("三連単", "1-2-3"),
        ("馬連", "1,2,3[BOX]"),
        ("馬単", "1,2/3,4"),
        ("三連単", "1/2,3/4,5"),
        ("馬連", "1>2,3[流し]"),
        ("三連複", "1,2>3,4[流し]"),
        ("馬単", "1>2,3[2着流し]"),
        ("三連単", "5,7>1,2[1・3着流し]"),
        ("三連単", "1>2,3,4[流しマルチ]"),
    ])
    func 保存した買い目を開き直すと同じ買い目に組み立て直せる(ticketTypeName: String, selection: String) {
        #expect(SelectionInput(parsing: selection, ticketTypeName: ticketTypeName).builtSelection == selection)
    }

    @Test func `着順を区別する券種で着順の指定がない流しは 1 着流しとして開く`() {
        let input = SelectionInput(parsing: "1>2,3[流し]", ticketTypeName: "馬単")
        #expect(input.nagashiPlacement == .leading(axisCount: 1))
        #expect(input.builtSelection == "1>2,3[1着流し]")
    }

    @Test func 券種が決まらない旧形式の買い目は書かれた頭数を手動の頭数として開く() {
        let normal = SelectionInput(parsing: "1-2", ticketTypeName: "WIN5")
        #expect(normal.manualHorseCount == 2)
        #expect(normal.effectiveHorseCount == 2)
        #expect(normal.builtSelection == "1-2")
        let formation = SelectionInput(parsing: "1/2/3,4", ticketTypeName: "")
        #expect(formation.manualHorseCount == 3)
        #expect(formation.builtSelection == "1/2/3,4")
    }

    // MARK: - 頭数と買い方

    @Test(arguments: [("単勝", 1), ("応援馬券", 1), ("馬連", 2), ("枠単", 2), ("三連複", 3)])
    func 頭数は券種から決まる(ticketTypeName: String, horseCount: Int) {
        var input = SelectionInput()
        input.ticketTypeName = ticketTypeName
        input.manualHorseCount = 3
        #expect(input.effectiveHorseCount == horseCount)
    }

    @Test func 流しは点数を数えられる券種でだけ選べる() {
        var input = SelectionInput()
        input.ticketTypeName = "WIN5"
        #expect(!input.availableBetStyles.contains(.nagashi))
        input.ticketTypeName = "ワイド"
        #expect(input.availableBetStyles == BetStyle.allCases)
    }

    @Test func `1 頭の券種と選べない買い方では通常の買い目になる`() {
        var input = SelectionInput()
        input.betStyle = .box
        input.boxHorses = [1, 2]
        input.horse1 = 4
        input.ticketTypeName = "単勝"
        #expect(input.effectiveBetStyle == .normal)
        #expect(input.builtSelection == "4")
        input.ticketTypeName = "WIN5"
        input.manualHorseCount = 2
        input.betStyle = .nagashi
        #expect(input.effectiveBetStyle == .normal)
    }

    @Test func `2 頭の券種では 3 頭目の馬番と軸 2 頭の指定を使わない`() {
        var input = SelectionInput()
        input.ticketTypeName = "馬連"
        input.horse1 = 1; input.horse2 = 2; input.horse3 = 3
        #expect(input.builtSelection == "1-2")
        input.nagashiAxisCount = 2
        #expect(input.effectiveNagashiAxisCount == 1)
    }

    // MARK: - 選択が足りない買い目

    @Test func 選択が足りなければ買い目は空になる() {
        var input = SelectionInput()
        input.ticketTypeName = "三連複"
        input.betStyle = .box
        #expect(input.builtSelection.isEmpty)
        input.betStyle = .formation
        input.formLeg1 = [1]; input.formLeg2 = [2]
        #expect(input.builtSelection.isEmpty)
        input.betStyle = .nagashi
        input.nagashiAxis1 = 1
        #expect(input.builtSelection.isEmpty)
        input.nagashiAxisCount = 2
        input.nagashiOpponents = [3]
        #expect(input.builtSelection.isEmpty)
    }

    // MARK: - 選択の切り替え

    @Test func ボックスとフォーメーションの馬番は選ぶたびに付け外しが切り替わる() {
        var input = SelectionInput()
        input.toggleBox(3); input.toggleBox(1); input.toggleBox(3)
        #expect(input.boxHorses == [1])
        input.toggleFormation(leg: 1, 1)
        input.toggleFormation(leg: 2, 2)
        input.toggleFormation(leg: 3, 3)
        input.toggleFormation(leg: 3, 3)
        #expect([input.formLeg1, input.formLeg2, input.formLeg3] == [[1], [2], []])
    }

    @Test func `流しの軸に選んだ馬は相手と他の軸から外れもう一度選ぶと軸から外れる`() {
        var input = SelectionInput()
        input.toggleNagashiOpponent(5)
        input.selectNagashiAxis(1, 5)
        #expect(input.nagashiAxis1 == 5)
        #expect(input.nagashiOpponents.isEmpty)
        input.selectNagashiAxis(2, 5)
        #expect(input.nagashiAxis1 == -1)
        #expect(input.nagashiAxis2 == 5)
        input.selectNagashiAxis(2, 5)
        #expect(input.nagashiAxis2 == -1)
    }

    @Test func 軸の馬を相手に選ぶと軸から外れる() {
        var input = SelectionInput()
        input.selectNagashiAxis(1, 1)
        input.selectNagashiAxis(2, 2)
        input.toggleNagashiOpponent(1)
        input.toggleNagashiOpponent(2)
        #expect(input.nagashiAxis1 == -1)
        #expect(input.nagashiAxis2 == -1)
        #expect(input.nagashiOpponents == [1, 2])
    }

    @Test(arguments: [true, false])
    func 券種や買い方を変えると馬番の選択がすべて外れる(resetStyle: Bool) {
        var input = SelectionInput(parsing: "5,7>1,2[1・3着流し]", ticketTypeName: "三連単")
        input.horse1 = 1; input.boxHorses = [1]; input.formLeg1 = [1]

        input.clearSelections(resetStyle: resetStyle)

        #expect(input.builtSelection.isEmpty)
        #expect([input.horse1, input.nagashiAxis1, input.nagashiAxis2] == [-1, -1, -1])
        #expect(input.boxHorses.isEmpty && input.formLeg1.isEmpty && input.nagashiOpponents.isEmpty)
        #expect(input.betStyle == (resetStyle ? .normal : .nagashi))
        #expect(input.nagashiAxisCount == (resetStyle ? 1 : 2))
        #expect(input.nagashiPlacement == .leading(axisCount: resetStyle ? 1 : 2))
    }

    // MARK: - 流しの列見出し

    @Test(arguments: [
        ("馬連", "1>2[流し]", ["軸", "相手"]),
        ("馬単", "1>2[2着流し]", ["2着", "相手"]),
        ("三連単", "1,2>3[1・3着流し]", ["1着", "3着", "相手"]),
        ("三連単", "1,2>3[流しマルチ]", ["軸1", "軸2", "相手"]),
    ])
    func 流しの列見出しは着順を指定していれば軸の列に着順を出す(ticketTypeName: String, selection: String, labels: [String]) {
        #expect(SelectionInput(parsing: selection, ticketTypeName: ticketTypeName).nagashiColumnLabels == labels)
    }
}
