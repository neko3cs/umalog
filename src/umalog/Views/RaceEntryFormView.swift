//
//  RaceEntryFormView.swift
//  umalog
//
//  Created by neko3cs on 2026/06/11.
//

import SwiftData
import SwiftUI

/// 出走馬の追加・編集フォーム。`entry` が nil なら新規追加、非 nil なら編集として動作する。
/// 馬名・騎手名・調教師名には過去の入力とプリセットからのオートコンプリート候補を表示する。
struct RaceEntryFormView: View {
    /// SwiftData のモデルコンテキスト。
    @Environment(\.modelContext) private var modelContext
    /// シートを閉じるためのアクション。
    @Environment(\.dismiss) private var dismiss

    /// 出走馬を追加する対象のレース。
    let race: Race
    /// 編集対象の出走馬。新規追加の場合は nil。
    var entry: RaceEntry?

    /// 全レースの出走馬。オートコンプリート候補の収集に使う。
    @Query private var allEntries: [RaceEntry]

    /// 入力中の出走馬の情報。
    @State private var input = EntryInput()

    /// 編集モードかどうか。
    private var isEditing: Bool {
        entry != nil
    }

    /// 過去に入力した馬名からの部分一致候補。
    private var horseNameSuggestions: [String] {
        EntryInput.suggestions(for: input.horseName, from: allEntries.map(\.horseName))
    }

    /// 過去の入力と JRA プリセットを合わせた騎手名の部分一致候補。
    private var jockeyNameSuggestions: [String] {
        EntryInput.suggestions(for: input.jockeyName, from: allEntries.map(\.jockeyName) + jockeyPresets)
    }

    /// 過去の入力と JRA プリセットを合わせた調教師名の部分一致候補。
    private var trainerNameSuggestions: [String] {
        EntryInput.suggestions(for: input.trainerName, from: allEntries.map(\.trainerName) + trainerPresets)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("出走馬情報") {
                    HStack {
                        Text("馬番")
                        Spacer()
                        TextField("馬番", value: $input.horseNumber, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 60)
                    }

                    TextField("馬名", text: $input.horseName)
                        .autocorrectionDisabled()

                    if !horseNameSuggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(horseNameSuggestions, id: \.self) { name in
                                    Button(name) { input.horseName = name }
                                        .buttonStyle(.bordered)
                                        .font(.caption)
                                        .tint(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    TextField("騎手名", text: $input.jockeyName)
                        .autocorrectionDisabled()

                    if !jockeyNameSuggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(jockeyNameSuggestions, id: \.self) { name in
                                    Button(name) { input.jockeyName = name }
                                        .buttonStyle(.bordered)
                                        .font(.caption)
                                        .tint(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    TextField("調教師名（任意）", text: $input.trainerName)
                        .autocorrectionDisabled()

                    if !trainerNameSuggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(trainerNameSuggestions, id: \.self) { name in
                                    Button(name) { input.trainerName = name }
                                        .buttonStyle(.bordered)
                                        .font(.caption)
                                        .tint(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section("予想印") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 10) {
                        ForEach(PredictionMark.allCases, id: \.self) { mark in
                            Button {
                                input.toggleMark(mark)
                            } label: {
                                Text(mark.rawValue)
                                    .font(.title2)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        input.mark == mark
                                            ? Color.accentColor.opacity(0.25)
                                            : Color.secondary.opacity(0.1),
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("mark-button-\(mark.rawValue)")
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("着順") {
                    Picker("着順", selection: $input.finishPosition) {
                        Text("未入力").tag(nil as Int?)
                        ForEach(1 ... max(18, (race.entries ?? []).count), id: \.self) { position in
                            Text("\(position)着").tag(position as Int?)
                        }
                    }
                    .accessibilityIdentifier("entry-finish-position-picker")
                }
            }
            .navigationTitle(isEditing ? "出走馬を編集" : "出走馬を追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "更新" : "追加") {
                        input.save(editing: entry, race: race, in: modelContext)
                        dismiss()
                    }
                    .disabled(!input.canSave)
                }
            }
            .keyboardDoneBar()
            .onAppear { loadIfEditing() }
        }
    }

    /// 編集モードなら編集対象の値を、新規モードなら既存出走馬の最大馬番 + 1 を入力フィールドに設定する。
    private func loadIfEditing() {
        input = entry.map { EntryInput(entry: $0) } ?? EntryInput(nextIn: race)
    }
}
