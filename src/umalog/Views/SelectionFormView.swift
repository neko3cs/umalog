//
//  SelectionFormView.swift
//  umalog
//
//  Created by neko3cs on 2026/06/11.
//

import SwiftData
import SwiftUI

// MARK: - SelectionFormView

/// 買い目 1 件の入力シート。出走馬が登録済みなら馬番選択 UI、未登録ならテキスト入力を提供する。
struct SelectionFormView: View {
    /// シートを閉じるためのアクション。
    @Environment(\.dismiss) private var dismiss

    /// 買い目の対象レース。出走馬の有無で入力 UI を切り替える。
    let race: Race
    /// 編集対象のドラフト。新規追加の場合は nil。
    let existing: BetSelectionDraft?
    /// 保存確定時に呼ばれるハンドラ。
    let onSave: (BetSelectionDraft) -> Void

    /// SwiftData から取得した全券種。
    @Query(sort: \TicketType.sortIndex) private var ticketTypes: [TicketType]

    /// 選択中の券種。アプリが扱う券種のいずれか、または未選択（nil）。
    @State private var selectedTicketType: TicketType?
    /// 編集対象が旧カスタム券種（アプリが扱わない券種）の場合の元の券種。券種を選び直さなければそのまま保存する。
    @State private var legacyTicketType: TicketType?
    /// 編集対象が旧カスタム券種の場合の元の券種名。
    @State private var legacyTicketTypeName: String = ""
    /// 出走馬から馬番を選ぶ入力の状態。券種名は `current` で現在の券種に合わせてから使う。
    @State private var input = SelectionInput()
    /// 出走馬未登録時にテキスト入力される買い目文字列。
    @State private var selectionText: String = ""
    /// 入力中の 1 口あたりの金額（円）。
    @State private var unitPrice: Int = 100
    /// 初期値の読み込みが完了したかどうか。読み込み中に onChange のリセットが走らないようにするためのフラグ。
    @State private var hasFinishedInitialLoad: Bool = false

    /// 編集モードかどうか。
    private var isEditing: Bool {
        existing != nil
    }

    /// 対象レースの出走馬を馬番昇順で返す。
    private var sortedEntries: [RaceEntry] {
        (race.entries ?? []).sorted { $0.horseNumber < $1.horseNumber }
    }

    /// 出走馬が登録されているかどうか。
    private var hasEntries: Bool {
        !sortedEntries.isEmpty
    }

    /// 選択できる券種（アプリが扱う券種）。旧バージョンの設定画面で追加された任意名の券種は含めない。
    private var selectableTicketTypes: [TicketType] {
        ticketTypes.filter(\.isPreset)
    }

    /// 現在の券種名に合わせた入力の状態。
    private var current: SelectionInput {
        var resolved = input
        resolved.ticketTypeName = currentTicketTypeName
        return resolved
    }

    /// 保存する買い目文字列。出走馬があれば選択 UI から、なければテキスト入力から得る。
    private var selection: String {
        hasEntries ? current.builtSelection : selectionText
    }

    /// 現在の券種名。券種を選んでいればその名前、未選択なら旧カスタム券種名（なければ空文字）。
    private var currentTicketTypeName: String {
        selectedTicketType?.name ?? legacyTicketTypeName
    }

    /// 現在の入力から算出した組合せ点数（最低 1）。
    private var currentCombinationCount: Int {
        max(1, Bet.combinationCount(selection: selection, ticketTypeName: currentTicketTypeName))
    }

    /// 現在の入力から算出した購入額（単価 × 組合せ点数）。
    private var computedPurchase: Int {
        unitPrice * currentCombinationCount
    }

    var body: some View {
        NavigationStack {
            Form {
                ticketTypeSection
                selectionSection
                unitPriceSection
            }
            .navigationTitle(isEditing ? "買い目を編集" : "買い目を追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .keyboardDoneBar()
            .onAppear { setupInitialState() }
            .onChange(of: selectedTicketType) { _, _ in resetIfUserChange(resetStyle: true) }
            .onChange(of: input.betStyle) { _, _ in resetIfUserChange(resetStyle: false) }
            .onChange(of: input.manualHorseCount) { _, _ in resetIfUserChange(resetStyle: false) }
            .onChange(of: input.nagashiAxisCount) { _, _ in resetIfUserChange(resetStyle: false) }
        }
    }

    // MARK: - Ticket Type Section

    /// 券種選択のセクション。旧カスタム券種の買い目を編集中は、未選択の位置にその券種名を表示する。
    private var ticketTypeSection: some View {
        Section("券種") {
            Picker("券種", selection: $selectedTicketType) {
                Text(legacyTicketTypeName.isEmpty ? "未選択" : legacyTicketTypeName).tag(nil as TicketType?)
                ForEach(selectableTicketTypes) { ticketType in
                    Text(ticketType.name).tag(ticketType as TicketType?)
                }
            }
            .accessibilityIdentifier("ticket-type-picker")
        }
    }

    // MARK: - Selection Section

    /// 頭数・買い方・馬番（またはテキスト）を入力する買い目セクション。
    private var selectionSection: some View {
        Section("買い目") {
            if current.autoHorseCount == nil {
                Picker("頭数", selection: $input.manualHorseCount) {
                    Text("1頭").tag(1)
                    Text("2頭").tag(2)
                    Text("3頭").tag(3)
                }
                .pickerStyle(.segmented)
            }

            if hasEntries, current.effectiveHorseCount >= 2 {
                Picker("買い方", selection: $input.betStyle) {
                    ForEach(current.availableBetStyles, id: \.self) {
                        Text($0.rawValue).tag($0)
                    }
                }
                .pickerStyle(.segmented)
            }

            if hasEntries, current.effectiveBetStyle == .nagashi {
                nagashiOptionPickers
            }

            if hasEntries {
                selectionRows
            } else {
                TextField("買い目（例: 1-2-3）", text: $selectionText)
                Text("出走馬を先に登録すると馬番から選択できます")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("流しは「軸>相手[流し]」で入力できます（例: 1>2,3[流し]、1>2,3[1着流し]、1>2,3[流しマルチ]）")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if hasEntries, !current.builtSelection.isEmpty {
                LabeledContent("買い目", value: current.builtSelection)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Unit Price Section

    /// 単価入力と購入額プレビューのセクション。
    private var unitPriceSection: some View {
        Section("金額") {
            HStack {
                Text("1口あたり")
                Spacer()
                TextField("金額", value: $unitPrice, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 100)
                Text("円")
            }
            if currentCombinationCount > 1 {
                LabeledContent("この買い目の購入額") {
                    Text("¥\(unitPrice.formatted()) × \(currentCombinationCount)点 = ¥\(computedPurchase.formatted())")
                        .foregroundStyle(.secondary)
                }
            } else {
                LabeledContent("この買い目の購入額", value: "¥\(computedPurchase.formatted())")
            }
        }
    }

    // MARK: - Toolbar

    /// キャンセル・保存・キーボード閉じるボタンのツールバー。
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("キャンセル") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button(isEditing ? "更新" : "追加") {
                save()
            }
            .disabled(selection.isEmpty || unitPrice <= 0)
        }
    }

    // MARK: - Selection Rows

    /// 買い方に応じた馬番選択 UI（通常: ピッカー / ボックス: チェック行 / フォーメーション: 軸別チェック）。
    @ViewBuilder
    private var selectionRows: some View {
        switch current.effectiveBetStyle {
        case .normal:
            horsePicker(label: "1頭目", selection: $input.horse1)
            if current.effectiveHorseCount >= 2 {
                horsePicker(label: "2頭目", selection: $input.horse2)
            }
            if current.effectiveHorseCount >= 3 {
                horsePicker(label: "3頭目", selection: $input.horse3)
            }

        case .box:
            ForEach(sortedEntries) { entry in
                Button {
                    input.toggleBox(entry.horseNumber)
                } label: {
                    HStack {
                        Text("\(entry.horseNumber)番 \(entry.horseName)")
                            .foregroundStyle(.primary)
                        Spacer()
                        if input.boxHorses.contains(entry.horseNumber) {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                }
            }

        case .formation:
            HStack {
                Text("馬番 / 馬名")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                legLabel("軸1")
                legLabel("軸2")
                if current.effectiveHorseCount >= 3 {
                    legLabel("軸3")
                }
            }
            ForEach(sortedEntries) { entry in
                HStack(spacing: 6) {
                    Text("\(entry.horseNumber)番")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 30)
                    Text(entry.horseName)
                        .lineLimit(1)
                    Spacer()
                    legToggle(isOn: input.formLeg1.contains(entry.horseNumber)) {
                        input.toggleFormation(leg: 1, entry.horseNumber)
                    }
                    .accessibilityIdentifier("formation-leg1-\(entry.horseNumber)")
                    legToggle(isOn: input.formLeg2.contains(entry.horseNumber)) {
                        input.toggleFormation(leg: 2, entry.horseNumber)
                    }
                    .accessibilityIdentifier("formation-leg2-\(entry.horseNumber)")
                    if current.effectiveHorseCount >= 3 {
                        legToggle(isOn: input.formLeg3.contains(entry.horseNumber)) {
                            input.toggleFormation(leg: 3, entry.horseNumber)
                        }
                        .accessibilityIdentifier("formation-leg3-\(entry.horseNumber)")
                    }
                }
            }

        case .nagashi:
            nagashiRows
        }
    }

    // MARK: - Helpers

    /// 通常買い用の馬番ピッカー行を生成する。
    /// - Parameters:
    ///   - label: 行ラベル（例: 「1頭目」）。
    ///   - selection: 選択された馬番のバインディング（-1 は未選択）。
    /// - Returns: 馬番ピッカーのビュー。
    private func horsePicker(label: String, selection: Binding<Int>) -> some View {
        Picker(label, selection: selection) {
            Text("未選択").tag(-1)
            ForEach(sortedEntries) { entry in
                Text("\(entry.horseNumber)番 \(entry.horseName)").tag(entry.horseNumber)
            }
        }
    }

    /// フォーメーションのヘッダーに表示する軸ラベルを生成する。
    /// - Parameter text: ラベル文字列（例: 「軸1」）。
    /// - Returns: 軸ラベルのビュー。
    private func legLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .frame(width: 44)
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
    }

    /// フォーメーションの軸選択チェックボタンを生成する。
    /// `Form` 内の `Toggle` はタップを取りこぼすことがあるため `Button` + チェックマークで実装する。
    /// - Parameters:
    ///   - isOn: 選択状態。
    ///   - action: タップ時のアクション。
    /// - Returns: チェックボタンのビュー。
    private func legToggle(isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: isOn ? "checkmark.square.fill" : "square")
                .font(.title3)
                .foregroundStyle(isOn ? Color.accentColor : Color.secondary.opacity(0.4))
                .frame(width: 44)
        }
        .buttonStyle(.plain)
    }

    /// ユーザー操作による券種・買い方の変更時に馬番選択をリセットする。初期値読み込み中は何もしない。
    /// - Parameter resetStyle: 買い方も通常に戻すかどうか。
    private func resetIfUserChange(resetStyle: Bool) {
        guard hasFinishedInitialLoad else { return }
        input.clearSelections(resetStyle: resetStyle)
        selectionText = ""
    }

    // MARK: - Load / Save

    /// 初期値を読み込み、次のランループで読み込み完了フラグを立てる。
    /// フラグ設定を遅延させるのは、読み込みが発火させる onChange でリセットが走るのを防ぐため。
    private func setupInitialState() {
        guard !hasFinishedInitialLoad else { return }
        loadFromExisting()
        DispatchQueue.main.async { hasFinishedInitialLoad = true }
    }

    /// 編集対象ドラフトの買い目文字列をパースし、買い方・馬番選択の各状態に展開する。
    private func loadFromExisting() {
        guard let existing else { return }
        if existing.ticketType?.isPreset == true {
            selectedTicketType = existing.ticketType
        } else {
            legacyTicketType = existing.ticketType
            legacyTicketTypeName = existing.displayTicketTypeName
        }
        unitPrice = existing.unitPrice

        if hasEntries {
            input = SelectionInput(parsing: existing.selection, ticketTypeName: currentTicketTypeName)
        } else {
            selectionText = existing.selection
        }
    }

    /// 入力値からドラフトを組み立てて保存ハンドラに渡し、シートを閉じる。
    private func save() {
        let draft = BetSelectionDraft(
            ticketType: selectedTicketType ?? legacyTicketType,
            ticketTypeName: currentTicketTypeName,
            selection: selection,
            unitPrice: unitPrice,
        )
        onSave(draft)
        dismiss()
    }
}

// MARK: - Nagashi

extension SelectionFormView {
    /// 流し買いの軸の頭数と着順指定のピッカー。
    @ViewBuilder
    private var nagashiOptionPickers: some View {
        if current.effectiveHorseCount >= 3 {
            Picker("軸の頭数", selection: $input.nagashiAxisCount) {
                Text("軸1頭").tag(1)
                Text("軸2頭").tag(2)
            }
            .pickerStyle(.segmented)
        }
        if current.isOrderedTicketType {
            Picker("軸の着順", selection: $input.nagashiPlacement) {
                ForEach(
                    NagashiPlacement.options(horseCount: current.effectiveHorseCount, axisCount: current.effectiveNagashiAxisCount),
                    id: \.self,
                ) {
                    Text($0.label).tag($0)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    /// 流し買いの馬番選択行（軸は列ごとに 1 頭、相手は複数選択）。
    @ViewBuilder
    private var nagashiRows: some View {
        HStack {
            Text("馬番 / 馬名")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            ForEach(current.nagashiColumnLabels, id: \.self) { legLabel($0) }
        }
        ForEach(sortedEntries) { entry in
            let number = entry.horseNumber
            HStack(spacing: 6) {
                Text("\(number)番")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 30)
                Text(entry.horseName)
                    .lineLimit(1)
                Spacer()
                legToggle(isOn: input.nagashiAxis1 == number) { input.selectNagashiAxis(1, number) }
                    .accessibilityIdentifier("nagashi-axis1-\(number)")
                if current.effectiveNagashiAxisCount >= 2 {
                    legToggle(isOn: input.nagashiAxis2 == number) { input.selectNagashiAxis(2, number) }
                        .accessibilityIdentifier("nagashi-axis2-\(number)")
                }
                legToggle(isOn: input.nagashiOpponents.contains(number)) { input.toggleNagashiOpponent(number) }
                    .accessibilityIdentifier("nagashi-opponent-\(number)")
            }
        }
    }
}
