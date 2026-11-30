//
//  CombinationCountTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import Testing
@testable import umalog

/// 1 券種分の、買い方ごとの期待点数。
private struct CombinationCase: Sendable, CustomTestStringConvertible {
    /// 券種名。
    let name: String
    /// 通常 `1` の点数。
    let normal: Int
    /// BOX `1,2,3,4[BOX]` の点数。
    let box: Int
    /// フォーメーション `1,2/1,2,3` の点数。
    let formation: Int
    /// 流し `1>2,3,4[流し]` の点数。
    let nagashi: Int

    /// テスト結果に表示する券種名。
    var testDescription: String {
        name
    }
}

/// 全券種の期待点数。
/// 単勝・複勝・応援馬券は 1 頭の券種なので BOX・流しは成立しない（0 点）。応援馬券は単勝と複勝の 2 点。フォーメーションは入力画面で選べないため、
/// 計算上は各軸の積のままになる。
private let combinationCases: [CombinationCase] = [
    .init(name: "単勝", normal: 1, box: 0, formation: 6, nagashi: 0),
    .init(name: "複勝", normal: 1, box: 0, formation: 6, nagashi: 0),
    .init(name: "枠連", normal: 1, box: 6, formation: 3, nagashi: 3),
    .init(name: "馬連", normal: 1, box: 6, formation: 3, nagashi: 3),
    .init(name: "ワイド", normal: 1, box: 6, formation: 3, nagashi: 3),
    .init(name: "馬単", normal: 1, box: 12, formation: 4, nagashi: 3),
    .init(name: "三連複", normal: 1, box: 4, formation: 0, nagashi: 3),
    .init(name: "三連単", normal: 1, box: 24, formation: 0, nagashi: 6),
    .init(name: "枠単", normal: 1, box: 12, formation: 4, nagashi: 3),
    .init(name: "応援馬券", normal: 2, box: 0, formation: 6, nagashi: 0),
]

/// 組合せ点数の規則（通常・BOX・フォーメーション）と、買い目ドラフトの購入額。流しは `流し買い目Test` で確かめる。
@MainActor
struct 組合せ点数Test {
    // MARK: - 表の行

    @Test(arguments: [
        // 通常: 空は 0 点、馬番を並べただけの買い目は頭数によらず 1 点
        ("", "単勝", 0),
        ("5", "単勝", 1),
        ("1-2", "馬連", 1),
        ("1-2-3", "三連単", 1),
        // BOX: 順不同は nCk、順序ありは nPk。頭数が足りない・券種が未知なら 0 点
        ("1,2,3[BOX]", "馬連", 3),
        ("1,2,3,4[BOX]", "ワイド", 6),
        ("1,2,3[BOX]", "馬単", 6),
        ("1,2,3[BOX]", "枠単", 6),
        ("1,2,3,4[BOX]", "三連複", 4),
        ("1,2,3,4[BOX]", "三連単", 24),
        ("1,2,3[BOX]", "枠連", 3),
        ("1[BOX]", "馬連", 0),
        ("1,2[BOX]", "三連複", 0),
        ("1,2[BOX]", "三連単", 0),
        ("1,2,3[BOX]", "未知の券種", 0),
        // フォーメーション: 各軸の積から同じ馬を含む組を除き、順不同の券種では並び違いを 1 点にまとめる
        ("1/2,3,4", "馬連", 3),
        ("1,2/1,2", "馬連", 1), // (1,2)(2,1) → {1,2}
        ("1,2/1,2", "馬単", 2), // (1,2)(2,1)
        ("1,2/1,2", "枠単", 2),
        ("1/2,3/4,5,6", "三連単", 6),
        ("1/2,3/4,5,6", "三連複", 6),
        ("1,2/1,2,3/1,2,3", "三連複", 1), // 全頭が異なる組は {1,2,3} だけ
        ("1/2/3", "馬連", 0), // 列の数が券種の頭数と合わない
        ("1,2,3", "馬連", 1), // 区切りのない 1 列は通常の買い目として 1 点
    ])
    func 買い目と券種から組合せ点数が決まる(selection: String, ticketTypeName: String, expected: Int) {
        #expect(Bet.combinationCount(selection: selection, ticketTypeName: ticketTypeName) == expected)
    }

    @Test func 組合せ点数の期待値がすべての券種を網羅している() {
        #expect(combinationCases.map(\.name) == defaultTicketTypeNames.map(\.name))
    }

    @Test(arguments: combinationCases)
    fileprivate func 全券種で組合せ点数が券種の数え方に従う(expected: CombinationCase) {
        let name = expected.name
        #expect(Bet.combinationCount(selection: "1", ticketTypeName: name) == expected.normal)
        #expect(Bet.combinationCount(selection: "1,2,3,4[BOX]", ticketTypeName: name) == expected.box)
        // 2 軸: (1,2)(1,3)(2,1)(2,3) → 順不同なら {1,2}{1,3}{2,3} の 3 点、順序ありなら 4 点
        #expect(Bet.combinationCount(selection: "1,2/1,2,3", ticketTypeName: name) == expected.formation)
        // 軸 1 頭・相手 3 頭: 2 頭の券種は 3 点、三連複は 3C2 = 3 点、三連単（1 着流し）は 3P2 = 6 点
        #expect(Bet.combinationCount(selection: "1>2,3,4[流し]", ticketTypeName: name) == expected.nagashi)
    }

    // MARK: - BOX の公式

    @Test(arguments: 2 ... 18)
    func `BOX の点数は n 頭から選ぶ組合せと順列の数になる`(horseCount: Int) {
        let selection = (1 ... horseCount).map { "\($0)" }.joined(separator: ",") + "[BOX]"
        let pairs = horseCount * (horseCount - 1)
        let triples = pairs * (horseCount - 2)
        #expect(Bet.combinationCount(selection: selection, ticketTypeName: "馬連") == pairs / 2)
        #expect(Bet.combinationCount(selection: selection, ticketTypeName: "馬単") == pairs)
        #expect(Bet.combinationCount(selection: selection, ticketTypeName: "三連複") == triples / 6)
        #expect(Bet.combinationCount(selection: selection, ticketTypeName: "三連単") == triples)
    }

    // MARK: - フォーメーションの性質

    @Test func 馬連フォーメーションの点数は列の順序に依存しない() {
        for leg1Size in 1 ... 5 {
            for leg2Size in 1 ... 5 {
                let leg1 = (1 ... leg1Size).map { "\($0)" }.joined(separator: ",")
                let leg2 = (3 ... (2 + leg2Size)).map { "\($0)" }.joined(separator: ",")
                #expect(
                    Bet.combinationCount(selection: "\(leg1)/\(leg2)", ticketTypeName: "馬連")
                        == Bet.combinationCount(selection: "\(leg2)/\(leg1)", ticketTypeName: "馬連"),
                    "\(leg1)/\(leg2)",
                )
            }
        }
    }

    @Test func 馬連フォーメーションで馬番を追加すると点数が減らない() {
        let pivot = "10,11,12,13"
        for baseSize in 1 ... 4 {
            let base = (1 ... baseSize).map { "\($0)" }.joined(separator: ",")
            let extended = base + ",\(baseSize + 1)"
            #expect(
                Bet.combinationCount(selection: "\(extended)/\(pivot)", ticketTypeName: "馬連")
                    >= Bet.combinationCount(selection: "\(base)/\(pivot)", ticketTypeName: "馬連"),
            )
        }
    }

    // MARK: - 流しに対応する券種

    @Test func 枠単は着順を区別する流しの券種として扱われる() {
        #expect(NagashiSelection.horseCount(ticketTypeName: "枠単") == 2)
        #expect(NagashiSelection.isOrdered(ticketTypeName: "枠単"))
        #expect(Bet.combinationCount(selection: "1>2,3,4[2着流し]", ticketTypeName: "枠単") == 3)
        #expect(Bet.combinationCount(selection: "1>2,3,4[流しマルチ]", ticketTypeName: "枠単") == 6)
    }

    @Test func 応援馬券は流しに対応しない券種として扱われる() {
        #expect(NagashiSelection.horseCount(ticketTypeName: "応援馬券") == nil)
        #expect(NagashiSelection.isOrdered(ticketTypeName: "応援馬券") == false)
    }

    // MARK: - 買い目ドラフトの購入額

    @Test(arguments: [
        ("枠単", "1,2,3[BOX]", 200, 6, 1200),
        ("応援馬券", "5", 100, 2, 200), // 単勝と複勝の 2 点
        ("WIN5", "1-2-3-4-5", 100, 1, 100), // 旧カスタム券種も 1 点として数える
        ("馬連", "", 100, 1, 100), // 点数が 0 でも最低 1 点
    ])
    func `買い目ドラフトの購入額は単価と最低 1 点の組合せ点数の積になる`(
        ticketTypeName: String, selection: String, unitPrice: Int, count: Int, purchase: Int,
    ) {
        let draft = BetSelectionDraft(ticketTypeName: ticketTypeName, selection: selection, unitPrice: unitPrice)
        #expect(draft.displayTicketTypeName == ticketTypeName)
        #expect(draft.combinationCount == count)
        #expect(draft.purchaseAmount == purchase)
    }
}
