//
//  RaceFormView.swift
//  umalog
//
//  Created by neko3cs on 2026/06/11.
//

import SwiftData
import SwiftUI

/// レースの追加・編集フォーム。`race` が nil なら新規追加、非 nil なら編集として動作する。
struct RaceFormView: View {
    /// SwiftData のモデルコンテキスト。
    @Environment(\.modelContext) private var modelContext
    /// シートを閉じるためのアクション。
    @Environment(\.dismiss) private var dismiss

    /// 編集対象のレース。新規追加の場合は nil。
    var race: Race?

    /// SwiftData から取得した全競馬場。
    @Query(sort: \Venue.sortIndex) private var venues: [Venue]

    /// 入力中のレース情報。
    @State private var input = RaceInput()

    /// 編集モードかどうか。
    private var isEditing: Bool {
        race != nil
    }

    /// 編集対象レースの出走馬（馬番昇順）。新規追加時は空。
    private var sortedEntries: [RaceEntry] {
        (race?.entries ?? []).sorted { $0.horseNumber < $1.horseNumber }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("レース情報") {
                    HStack {
                        Text("日付")
                        Spacer()
                        Text(input.date.japaneseShortDateString)
                            .foregroundStyle(.blue)
                            .overlay {
                                DatePicker("", selection: $input.date, displayedComponents: .date)
                                    .labelsHidden()
                                    .colorMultiply(.clear)
                            }
                    }
                    Picker("競馬場", selection: $input.venue) {
                        Text("未選択").tag(nil as Venue?)
                        ForEach(RaceCategory.allCases, id: \.self) { category in
                            Section(category.displayName) {
                                ForEach(venues.filter { $0.category == category.rawValue }) { venue in
                                    Text(venue.name).tag(venue as Venue?)
                                }
                            }
                        }
                    }
                    // 競馬場が 49 場あり、メニューでは一覧しづらいため区分の見出し付きの画面で選ぶ
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier("venue-picker")
                    LabeledContent("区分", value: input.category(editing: race).displayName)
                    Stepper("R\(input.raceNumber)", value: $input.raceNumber, in: 1 ... 12)
                    TextField("レース名（任意）", text: $input.raceName)
                    Picker("グレード", selection: $input.grade) {
                        ForEach(RaceGrade.allCases, id: \.rawValue) { g in
                            Text(g.displayName).tag(g.rawValue)
                        }
                    }
                }

                Section("コース") {
                    Picker("トラック", selection: $input.trackType) {
                        ForEach(TrackType.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("距離")
                        Spacer()
                        TextField("距離", value: $input.distance, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("m")
                    }

                    Picker("馬場状態", selection: $input.trackCondition) {
                        ForEach(Race.trackConditions, id: \.self) { condition in
                            Text(condition).tag(condition)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if isEditing {
                    Section("着順") {
                        if sortedEntries.isEmpty {
                            Text("出走馬を登録すると着順を選択できます")
                                .foregroundStyle(.secondary)
                        } else {
                            FinishPositionPicker(label: "1着", selection: $input.firstPlaceHorseNumber, entries: sortedEntries)
                                .accessibilityIdentifier("race-form-first-place-picker")
                            FinishPositionPicker(label: "2着", selection: $input.secondPlaceHorseNumber, entries: sortedEntries)
                                .accessibilityIdentifier("race-form-second-place-picker")
                            FinishPositionPicker(label: "3着", selection: $input.thirdPlaceHorseNumber, entries: sortedEntries)
                                .accessibilityIdentifier("race-form-third-place-picker")
                        }
                    }
                }
            }
            .navigationTitle(isEditing ? "レースを編集" : "レースを追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "更新" : "追加") {
                        input.save(editing: race, in: modelContext)
                        dismiss()
                    }
                }
            }
            .keyboardDoneBar()
            .onAppear { loadIfEditing() }
        }
    }

    /// 編集モードの場合、編集対象レースの値を入力フィールドに読み込む。
    private func loadIfEditing() {
        guard let race else { return }
        input = RaceInput(race: race)
    }
}
