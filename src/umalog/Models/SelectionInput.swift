//
//  SelectionInput.swift
//  umalog
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation

/// 出走馬から馬番を選んで買い目を組み立てる入力。買い方ごとの選択状態を持ち、買い目文字列と相互に変換する。
struct SelectionInput {
    /// 券種名。頭数・選べる買い方・着順の区別を決める。
    var ticketTypeName: String = ""
    /// 券種から頭数を決められない場合に使う手動指定の頭数。
    var manualHorseCount: Int = 1
    /// 選択中の買い方。
    var betStyle: BetStyle = .normal
    /// 通常買いの 1 頭目の馬番。-1 は未選択。
    var horse1: Int = -1
    /// 通常買いの 2 頭目の馬番。-1 は未選択。
    var horse2: Int = -1
    /// 通常買いの 3 頭目の馬番。-1 は未選択。
    var horse3: Int = -1
    /// ボックス買いで選択中の馬番。
    var boxHorses: Set<Int> = []
    /// フォーメーション買いの 1 列目の馬番。
    var formLeg1: Set<Int> = []
    /// フォーメーション買いの 2 列目の馬番。
    var formLeg2: Set<Int> = []
    /// フォーメーション買いの 3 列目の馬番。
    var formLeg3: Set<Int> = []
    /// 流し買いの軸の頭数（3 頭の券種でのみ 1 / 2 を選べる）。
    var nagashiAxisCount: Int = 1
    /// 流し買いの 1 頭目の軸の馬番。-1 は未選択。
    var nagashiAxis1: Int = -1
    /// 流し買いの 2 頭目の軸の馬番。-1 は未選択。
    var nagashiAxis2: Int = -1
    /// 流し買いの相手の馬番。
    var nagashiOpponents: Set<Int> = []
    /// 流し買いの軸の着順指定（着順を区別する券種のみ）。
    var nagashiPlacement: NagashiPlacement = .leading(axisCount: 1)

    /// 何も選んでいない入力を作る。
    init() {}

    /// 保存済みの買い目文字列を、買い方と馬番の選択状態に展開する。
    /// - Parameters:
    ///   - selection: 買い目文字列（例: `1-2`、`1,2,3[BOX]`、`1,2/3,4`、`1>2,3[流し]`）。
    ///   - ticketTypeName: 買い目の券種名。
    init(parsing selection: String, ticketTypeName: String) {
        self.ticketTypeName = ticketTypeName
        if let nagashi = NagashiSelection(selection: selection) {
            betStyle = .nagashi
            nagashiAxisCount = min(2, nagashi.axes.count)
            nagashiAxis1 = nagashi.axes[0]
            nagashiAxis2 = nagashi.axes.count > 1 ? nagashi.axes[1] : -1
            nagashiOpponents = Set(nagashi.opponents)
            nagashiPlacement = nagashi.isMulti
                ? NagashiPlacement(positions: [], isMulti: true)
                : nagashi.axisPositions.isEmpty
                ? .leading(axisCount: nagashiAxisCount)
                : NagashiPlacement(positions: nagashi.axisPositions)
        } else if selection.hasSuffix("[BOX]") {
            betStyle = .box
            boxHorses = Set(Self.numbers(in: selection.dropLast(5), separator: ","))
        } else if selection.contains("/") {
            betStyle = .formation
            let parts = selection.split(separator: "/")
            formLeg1 = Set(parts.first.map { Self.numbers(in: $0, separator: ",") } ?? [])
            formLeg2 = Set(parts.dropFirst().first.map { Self.numbers(in: $0, separator: ",") } ?? [])
            formLeg3 = Set(parts.dropFirst(2).first.map { Self.numbers(in: $0, separator: ",") } ?? [])
            manualHorseCount = parts.count >= 3 ? 3 : 2
        } else {
            betStyle = .normal
            let nums = Self.numbers(in: Substring(selection), separator: "-")
            manualHorseCount = max(1, min(3, nums.isEmpty ? 1 : nums.count))
            horse1 = nums.first ?? -1
            horse2 = nums.count > 1 ? nums[1] : -1
            horse3 = nums.count > 2 ? nums[2] : -1
        }
    }

    /// 券種から一意に決まる頭数。決められない券種（未選択・旧カスタム券種）なら nil。
    var autoHorseCount: Int? {
        switch ticketTypeName {
        case "単勝", "複勝", "応援馬券": 1
        default: NagashiSelection.horseCount(ticketTypeName: ticketTypeName)
        }
    }

    /// 実際に使う頭数。券種から決まればそれを、決まらなければ手動指定を使う。
    var effectiveHorseCount: Int {
        autoHorseCount ?? manualHorseCount
    }

    /// 選べる買い方。流しは組合せ点数を数えられる既知の券種でのみ選べる。
    var availableBetStyles: [BetStyle] {
        NagashiSelection.horseCount(ticketTypeName: ticketTypeName) == nil
            ? BetStyle.allCases.filter { $0 != .nagashi }
            : BetStyle.allCases
    }

    /// 実際に使う買い方。1 頭の買い目に BOX・フォーメーション・流しは成立しないため通常に固定する。
    var effectiveBetStyle: BetStyle {
        guard effectiveHorseCount >= 2, availableBetStyles.contains(betStyle) else { return .normal }
        return betStyle
    }

    /// 流し買いで実際に使う軸の頭数。2 頭の券種では常に 1 頭。
    var effectiveNagashiAxisCount: Int {
        effectiveHorseCount >= 3 ? nagashiAxisCount : 1
    }

    /// 券種が着順を区別するかどうか（馬単・枠単・三連単）。
    var isOrderedTicketType: Bool {
        NagashiSelection.isOrdered(ticketTypeName: ticketTypeName)
    }

    /// 選択状態から組み立てた買い目文字列。選択が足りなければ空文字。
    var builtSelection: String {
        switch effectiveBetStyle {
        case .normal:
            let picks = [horse1, effectiveHorseCount >= 2 ? horse2 : -1, effectiveHorseCount >= 3 ? horse3 : -1]
            return picks.filter { $0 >= 0 }.map { "\($0)" }.joined(separator: "-")
        case .box:
            guard !boxHorses.isEmpty else { return "" }
            return boxHorses.sorted().map { "\($0)" }.joined(separator: ",") + "[BOX]"
        case .formation:
            let legs = effectiveHorseCount >= 3 ? [formLeg1, formLeg2, formLeg3] : [formLeg1, formLeg2]
            guard legs.allSatisfy({ !$0.isEmpty }) else { return "" }
            return legs
                .map { $0.sorted().map { "\($0)" }.joined(separator: ",") }
                .joined(separator: "/")
        case .nagashi:
            let axes = effectiveNagashiAxisCount >= 2 ? [nagashiAxis1, nagashiAxis2] : [nagashiAxis1]
            guard axes.allSatisfy({ $0 >= 0 }), !nagashiOpponents.isEmpty else { return "" }
            return NagashiSelection(
                axes: axes,
                opponents: nagashiOpponents.sorted(),
                axisPositions: isOrderedTicketType ? nagashiPlacement.positions : [],
                isMulti: isOrderedTicketType && nagashiPlacement.isMulti,
            ).notation
        }
    }

    /// 流し買いの軸・相手の列見出し。着順を指定している場合は軸の列に着順を出す。
    var nagashiColumnLabels: [String] {
        let positioned = isOrderedTicketType && !nagashiPlacement.isMulti
        let axisLabels = (0 ..< effectiveNagashiAxisCount).map { idx in
            if positioned, idx < nagashiPlacement.positions.count {
                return "\(nagashiPlacement.positions[idx])着"
            }
            return effectiveNagashiAxisCount >= 2 ? "軸\(idx + 1)" : "軸"
        }
        return axisLabels + ["相手"]
    }

    /// 券種・買い方・頭数を変えたときに、馬番の選択をすべて外す。
    /// - Parameter resetStyle: 買い方と軸の頭数も初期値に戻すかどうか（券種を変えたとき）。
    mutating func clearSelections(resetStyle: Bool) {
        horse1 = -1; horse2 = -1; horse3 = -1
        boxHorses = []; formLeg1 = []; formLeg2 = []; formLeg3 = []
        nagashiAxis1 = -1; nagashiAxis2 = -1; nagashiOpponents = []
        if resetStyle {
            betStyle = .normal
            nagashiAxisCount = 1
        }
        nagashiPlacement = .leading(axisCount: resetStyle ? 1 : nagashiAxisCount)
    }

    /// ボックス買いの馬番の選択を切り替える。
    /// - Parameter number: 切り替える馬番。
    mutating func toggleBox(_ number: Int) {
        boxHorses.formSymmetricDifference([number])
    }

    /// フォーメーション買いの列の馬番の選択を切り替える。
    /// - Parameters:
    ///   - leg: 列（1〜3）。
    ///   - number: 切り替える馬番。
    mutating func toggleFormation(leg: Int, _ number: Int) {
        switch leg {
        case 1: formLeg1.formSymmetricDifference([number])
        case 2: formLeg2.formSymmetricDifference([number])
        default: formLeg3.formSymmetricDifference([number])
        }
    }

    /// 流し買いの軸を選ぶ。選択済みの馬をもう一度選ぶと外す。同じ馬が他の軸・相手に重ならないよう、そちらから外す。
    /// - Parameters:
    ///   - axisIndex: 対象の軸（1 または 2）。
    ///   - number: 選んだ馬番。
    mutating func selectNagashiAxis(_ axisIndex: Int, _ number: Int) {
        let current = axisIndex == 1 ? nagashiAxis1 : nagashiAxis2
        if nagashiAxis1 == number {
            nagashiAxis1 = -1
        }
        if nagashiAxis2 == number {
            nagashiAxis2 = -1
        }
        guard current != number else { return }
        nagashiOpponents.remove(number)
        if axisIndex == 1 {
            nagashiAxis1 = number
        } else {
            nagashiAxis2 = number
        }
    }

    /// 流し買いの相手の選択を切り替える。軸に選ばれている馬を相手にした場合は軸から外す。
    /// - Parameter number: 切り替える馬番。
    mutating func toggleNagashiOpponent(_ number: Int) {
        if nagashiAxis1 == number {
            nagashiAxis1 = -1
        }
        if nagashiAxis2 == number {
            nagashiAxis2 = -1
        }
        nagashiOpponents.formSymmetricDifference([number])
    }

    /// 区切り文字で区切られた馬番を取り出す。数字でない部分は読み飛ばす。
    /// - Parameters:
    ///   - text: 区切られた馬番の文字列。
    ///   - separator: 区切り文字。
    /// - Returns: 馬番（書かれた順）。
    private static func numbers(in text: Substring, separator: Character) -> [Int] {
        text.split(separator: separator).compactMap { Int($0) }
    }
}
