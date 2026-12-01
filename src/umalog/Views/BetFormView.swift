//
//  BetFormView.swift
//  umalog
//
//  Created by neko3cs on 2026/06/11.
//

import SwiftData
import SwiftUI

// MARK: - Supporting Types

/// 買い目入力シートの対象。`.sheet(item:)` に渡し、表示時点の編集対象を確実にシートへ渡すために使う。
/// - Note: `.sheet(isPresented:)` と別の `@State` で編集対象を持つと、初回表示時に古い値が読まれることがある（Issue #46）。
enum SelectionFormTarget: Identifiable {
    /// 買い目を新規追加する。
    case new
    /// 指定 ID のドラフトを編集する。
    case edit(UUID)

    /// シートの識別子。編集対象が変われば別のシートとして扱われる。
    var id: String {
        switch self {
        case .new: "new"
        case let .edit(draftId): draftId.uuidString
        }
    }

    /// 編集対象のドラフト ID。新規追加の場合は nil。
    var editingDraftId: UUID? {
        if case let .edit(draftId) = self {
            draftId
        } else {
            nil
        }
    }
}

// MARK: - BetFormView

/// 馬券の追加・編集フォーム。複数の買い目ドラフトと払戻額をまとめて 1 枚の馬券として保存する。
/// `bet` が nil なら新規追加、非 nil なら編集として動作する。
struct BetFormView: View {
    /// SwiftData のモデルコンテキスト。
    @Environment(\.modelContext) private var modelContext
    /// シートを閉じるためのアクション。
    @Environment(\.dismiss) private var dismiss

    /// 馬券を追加する対象のレース。
    let race: Race
    /// 編集対象の馬券。新規追加の場合は nil。
    var bet: Bet?

    /// 編集中の買い目ドラフトと払戻額。
    @State private var input = BetInput()
    /// 表示中の買い目入力シートの対象。nil ならシートは閉じている。
    @State private var selectionFormTarget: SelectionFormTarget?

    /// 編集モードかどうか。
    private var isEditing: Bool {
        bet != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                selectionsSection
                amountSection
            }
            .navigationTitle(isEditing ? "馬券を編集" : "馬券を追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .keyboardDoneBar()
            .sheet(item: $selectionFormTarget) { target in
                selectionFormSheet(for: target)
            }
            .onAppear { loadIfEditing() }
        }
    }

    // MARK: - Sections

    /// 買い目ドラフトの一覧と追加ボタンのセクション。
    private var selectionsSection: some View {
        Section("買い目") {
            ForEach(input.drafts) { draft in
                BetSelectionDraftRowView(draft: draft)
                    .contentShape(Rectangle())
                    .onTapGesture { selectionFormTarget = .edit(draft.id) }
            }
            .onDelete { indexSet in input.drafts.remove(atOffsets: indexSet) }
            Button {
                selectionFormTarget = .new
            } label: {
                Label("買い目を追加", systemImage: "plus")
            }
        }
    }

    /// 合計購入額の表示と払戻額入力のセクション。
    private var amountSection: some View {
        Section("金額") {
            LabeledContent("合計購入額", value: "¥\(input.totalPurchase.formatted())")
            HStack {
                Text("払戻額")
                Spacer()
                TextField("0", value: $input.payoutAmount, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 100)
                Text("円")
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
                input.save(editing: bet, race: race, in: modelContext)
                dismiss()
            }
            .disabled(!input.canSave)
        }
    }

    // MARK: - Sheet

    /// 買い目入力シートを生成する。編集対象のドラフトがあればその内容を初期値として渡す。
    /// - Parameter target: シートの対象（新規追加または編集するドラフト）。
    /// - Returns: 買い目入力シートのビュー。
    private func selectionFormSheet(for target: SelectionFormTarget) -> some View {
        let editId = target.editingDraftId
        let editDraft = editId.flatMap { id in input.drafts.first { $0.id == id } }
        return SelectionFormView(race: race, existing: editDraft) { savedDraft in
            input.commit(savedDraft, replacing: editId)
        }
    }

    // MARK: - Load

    /// 編集モードの場合、編集対象馬券の払戻額と買い目をドラフトに読み込む。
    private func loadIfEditing() {
        guard let bet else { return }
        input = BetInput(bet: bet)
    }
}

// MARK: - BetSelectionDraftRowView

/// 馬券フォーム内の買い目ドラフト 1 件分の行。券種・買い目・購入額内訳を表示する。
struct BetSelectionDraftRowView: View {
    /// 表示対象のドラフト。
    let draft: BetSelectionDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                TicketTypeBadge(name: draft.displayTicketTypeName)
                Text(draft.selection.isEmpty ? "（買い目未入力）" : draft.selection)
                    .foregroundStyle(draft.selection.isEmpty ? .secondary : .primary)
                Spacer()
            }
            if draft.combinationCount > 1 {
                Text("¥\(draft.unitPrice.formatted()) × \(draft.combinationCount)点 = ¥\(draft.purchaseAmount.formatted())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("¥\(draft.purchaseAmount.formatted())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
