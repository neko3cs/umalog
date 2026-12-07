//
//  RaceRecordingScenarioTests.swift
//  umalogUITests
//
//  Created by neko3cs on 2026/10/31.
//

import XCTest

/// 業務フロー「レース記録から収支確認まで」。レースを登録し、出走馬・予想印・馬券を記録して、着順と払戻を後から入力し、収支を確かめる。
/// レースの絞り込み、メモ、不要になった記録の削除もこの流れの中で確かめる。
/// - Note: 削除の取り消し（シェイク）は XCUITest から駆動できないため、Simulator のシェイク通知で手動確認する。
final class レース記録から収支確認までTest: UIテストケース {
    /// 出走馬入力シートで予想印を選ぶ。
    /// - Parameter mark: 予想印の記号。
    private func tapMark(_ mark: String) {
        tapWhenReady(findElement("mark-button-\(mark)"))
    }

    /// 着順のピッカーで馬を選ぶ。
    /// - Parameters:
    ///   - position: 着順の行（例: 「1着」）。
    ///   - horse: 選ぶ馬の表示（例: 「1番 本命馬」）。
    private func selectFinishPosition(_ position: String, horse: String) {
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", position)).firstMatch
        swipeUpUntilHittable(picker)
        picker.tap()
        tapMenuItem(horse)
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", position, horse))
                .firstMatch.waitForExistence(timeout: 5),
        )
    }

    /// メモ編集シートの入力欄に文字を打つ。
    /// - Note: 入力欄の上端はナビゲーションバーと重なるため少し下をタップし、表示アニメーション中のタップでフォーカスが入らなければタップし直す。
    /// - Parameter text: 入力する文字列。
    private func typeIntoMemoEditor(_ text: String) {
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        for _ in 0 ..< 3 where !app.keyboards.firstMatch.exists {
            editor.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
            _ = app.keyboards.firstMatch.waitForExistence(timeout: 2)
        }
        editor.typeText(text)
    }

    /// ナビゲーションリンクの行を左にスワイプして削除する。
    /// - Note: `swipeLeft()` は NavigationLink の行で不発や即座に閉じることがあるため、削除ボタンが出るまで繰り返し、出た時点ですぐタップする。
    /// - Parameter label: 削除する行に表示されている文字列。
    private func swipeLeftToDelete(rowLabeled label: String) {
        let row = hittableText(label)
        let deleteButton = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Delete' OR label == '削除'"))
            .firstMatch
        var revealed = false
        for _ in 0 ..< 3 {
            row.swipeLeft()
            if deleteButton.waitForExistence(timeout: 2) {
                revealed = true
                break
            }
        }
        XCTAssertTrue(revealed, "\(label) の削除ボタンが出ない")
        deleteButton.tap()
    }

    // MARK: - 記録から収支確認まで

    /// レース情報を入力して登録し、詳細画面を開く。区分は選んだ競馬場から決まる。
    /// - Parameter raceName: 登録するレース名。
    private func registerRace(_ raceName: String) {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        XCTAssertTrue(tabBar.buttons["レース"].exists && tabBar.buttons["収支"].exists && tabBar.buttons["設定"].exists)

        // レース情報を入力する。区分は選んだ競馬場から決まる
        openAddRaceForm()
        XCTAssertTrue(app.staticTexts["区分, 中央（JRA）"].waitForExistence(timeout: 5))
        let raceNameField = app.textFields["レース名（任意）"]
        tapWhenReady(raceNameField)
        raceNameField.typeText(raceName)
        selectVenue("帯広")
        XCTAssertTrue(app.staticTexts["区分, 地方（NAR）"].waitForExistence(timeout: 5))
        tapWhenReady(app.textFields["距離"])
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        closeNumberPad()
        app.navigationBars["レースを追加"].buttons["追加"].tap()
        openRaceDetail(raceName)
    }

    /// 出走馬を登録して予想印を付け、保存した出走馬を開き直して印を付け直す。
    /// - Parameter raceName: 記録するレース名。
    private func recordPrediction(_ raceName: String) {
        // 出走馬を登録し、予想印を付ける。騎手名・調教師名はプリセットの候補から選べる
        tapWhenReady(findElement("add-entry-button"))
        XCTAssertTrue(app.navigationBars["出走馬を追加"].waitForExistence(timeout: 5))
        let horseNameField = app.textFields["馬名"]
        tapWhenReady(horseNameField)
        horseNameField.typeText("本命馬")
        let jockeyField = app.textFields["騎手名"]
        tapWhenReady(jockeyField)
        jockeyField.typeText("ルメ")
        tapWhenReady(app.buttons["C.ルメール"])
        XCTAssertEqual(jockeyField.value as? String, "C.ルメール")
        let trainerField = app.textFields["調教師名（任意）"]
        tapWhenReady(trainerField)
        trainerField.typeText("国枝")
        tapWhenReady(app.buttons["国枝栄"])
        closeNumberPad()
        tapMark("◎")
        app.navigationBars["出走馬を追加"].buttons["追加"].tap()
        XCTAssertTrue(app.staticTexts["C.ルメール"].waitForExistence(timeout: 5))
        XCTAssertTrue(findElement("entry-mark-display").waitForExistence(timeout: 5))
        addEntry(horseName: "対抗馬")

        // 馬名は過去に入力した馬名から候補が出る
        tapWhenReady(findElement("add-entry-button"))
        let thirdHorseField = app.textFields["馬名"]
        tapWhenReady(thirdHorseField)
        thirdHorseField.typeText("本命")
        XCTAssertTrue(app.buttons["本命馬"].waitForExistence(timeout: 5))
        thirdHorseField.typeText("の弟")
        app.navigationBars["出走馬を追加"].buttons["追加"].tap()
        XCTAssertTrue(app.staticTexts["出走馬 3頭"].waitForExistence(timeout: 5))

        // 保存した出走馬を開き直して予想印を付け直す
        tapWhenReady(app.staticTexts["対抗馬"])
        XCTAssertTrue(app.navigationBars["出走馬を編集"].waitForExistence(timeout: 5))
        tapMark("○")
        app.navigationBars["出走馬を編集"].buttons["更新"].tap()
        XCTAssertTrue(app.navigationBars[raceName].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["○"].waitForExistence(timeout: 5))
    }

    /// 馬番を選んで馬券を登録する。結果待ちのうちは払戻 0 円として収支が出る。
    /// - Parameter raceName: 記録するレース名。
    private func recordBet(_ raceName: String) {
        // 馬番を選んで馬券を登録する。点数と購入額は自動で算出される
        openBetForm()
        openSelectionForm()
        selectTicketType("馬連")
        tapWhenReady(app.buttons["ボックス"])
        tapWhenReady(app.buttons["1番 本命馬"])
        tapWhenReady(app.buttons["2番 対抗馬"])
        tapWhenReady(app.buttons["3番 本命の弟"])
        XCTAssertTrue(sheetValue("買い目", "1,2,3[BOX]").waitForExistence(timeout: 5))
        XCTAssertTrue(sheetValue("この買い目の購入額", "¥100 × 3点 = ¥300").waitForExistence(timeout: 5))
        tapWhenReady(app.buttons["3番 本命の弟"])
        XCTAssertTrue(sheetValue("買い目", "1,2[BOX]").waitForExistence(timeout: 5))
        tapWhenReady(app.buttons["3番 本命の弟"])
        commitSelection()
        saveNewBet(raceName: raceName)
        // 結果待ちで記録を終えた時点では払戻 0 円として収支が出る
        XCTAssertTrue(app.staticTexts["収支 −¥300"].waitForExistence(timeout: 5))
    }

    /// 着順を入力し、保存した馬券を開き直して払戻額を入力する。
    /// - Parameter raceName: 記録するレース名。
    private func recordResult(_ raceName: String) {
        // 結果が出たら着順を入力する
        selectFinishPosition("1着", horse: "1番 本命馬")
        selectFinishPosition("2着", horse: "3番 本命の弟")
        selectFinishPosition("3着", horse: "2番 対抗馬")

        // レース編集シートからも着順を変更できる
        tapWhenReady(findElement("race-edit-menu"))
        tapWhenReady(findElement("edit-race-button"))
        XCTAssertTrue(app.navigationBars["レースを編集"].waitForExistence(timeout: 5))
        let secondPicker = findElement("race-form-second-place-picker")
        swipeUpUntilHittable(secondPicker)
        secondPicker.tap()
        tapMenuItem("2番 対抗馬")
        app.navigationBars["レースを編集"].buttons["更新"].tap()
        XCTAssertTrue(app.navigationBars[raceName].waitForExistence(timeout: 5))
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH '2着' AND label CONTAINS '2番 対抗馬'"))
                .firstMatch.waitForExistence(timeout: 5),
        )

        // 出走馬編集シートからも着順を設定できる（4着以降を含む）
        app.swipeDown()
        tapWhenReady(hittableText("対抗馬"))
        XCTAssertTrue(app.navigationBars["出走馬を編集"].waitForExistence(timeout: 5))
        let entryFinishPicker = findElement("entry-finish-position-picker")
        swipeUpUntilHittable(entryFinishPicker)
        entryFinishPicker.tap()
        tapMenuItem("4着")
        app.navigationBars["出走馬を編集"].buttons["更新"].tap()
        XCTAssertTrue(app.navigationBars[raceName].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["4着"].waitForExistence(timeout: 5))

        // 保存した馬券を開き直して払戻額を入力する
        let betRow = app.staticTexts["1,2,3[BOX]"]
        swipeUpUntilHittable(betRow)
        betRow.tap()
        XCTAssertTrue(app.navigationBars["馬券を編集"].waitForExistence(timeout: 5))
        // 入力欄には 0 が入っている。右端をタップして末尾にカーソルを置き、0 を消してから入力する
        let payoutField = app.textFields.firstMatch
        XCTAssertTrue(payoutField.waitForExistence(timeout: 5))
        payoutField.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        payoutField.typeText(XCUIKeyboardKey.delete.rawValue + "900")
        XCTAssertEqual(payoutField.value as? String, "900")
        closeNumberPad()
        app.navigationBars["馬券を編集"].buttons["更新"].tap()
        XCTAssertTrue(app.navigationBars[raceName].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["収支 +¥600"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["回収率 300%"].exists)
    }

    /// レースの所感をメモに残す。編集をキャンセルすれば元のままになる。
    /// - Parameter raceName: 記録するレース名。
    private func recordMemo(_ raceName: String) {
        // レースの所感をメモに残す
        swipeUpUntilHittable(app.staticTexts["タップして追加"])
        app.staticTexts["タップして追加"].tap()
        XCTAssertTrue(app.navigationBars["メモ"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["メモなし"].exists)
        app.navigationBars["メモ"].buttons["編集"].tap()
        XCTAssertTrue(app.navigationBars["メモを編集"].waitForExistence(timeout: 5))
        typeIntoMemoEditor("Discard me")
        app.navigationBars["メモを編集"].buttons["キャンセル"].tap()
        XCTAssertTrue(app.staticTexts["メモなし"].waitForExistence(timeout: 5))
        app.navigationBars["メモ"].buttons["編集"].tap()
        XCTAssertTrue(app.navigationBars["メモを編集"].waitForExistence(timeout: 5))
        typeIntoMemoEditor("Paddock looks good")
        app.navigationBars["メモを編集"].buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["Paddock looks good"].waitForExistence(timeout: 5))
        // 戻るボタンのラベルは前の画面のタイトルになるため、「編集」以外のボタンとして探す
        app.navigationBars["メモ"].buttons.matching(NSPredicate(format: "label != '編集'")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars[raceName].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Paddock looks good"].waitForExistence(timeout: 5))
    }

    /// レース一覧と収支画面で、開催日の期間ごとの収支を確かめる。
    /// - Parameter raceName: 記録するレース名。
    private func checkBalance(_ raceName: String) {
        // レース一覧と収支画面で、開催日の期間ごとの収支を確かめる
        backToRaceList()
        XCTAssertTrue(app.staticTexts["+¥600"].waitForExistence(timeout: 5))
        openTab("収支", title: "収支")
        XCTAssertTrue(app.staticTexts["¥300"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["¥900"].exists)
        XCTAssertTrue(app.staticTexts["300.0%"].exists)
        XCTAssertTrue(app.staticTexts["1 R"].exists)
        XCTAssertTrue(app.staticTexts[raceName].exists)

        // 期間指定で「今日」を押すと開始日と終了日が今日になる。"31日間" を "1日間" と誤判定しないよう括弧込みで比べる
        app.buttons["期間"].tap()
        let title = findElement("period-title")
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertFalse(title.label.contains("(1日間)"))
        tapWhenReady(findElement("today-button"))
        XCTAssertTrue(title.label.contains("(1日間)"))
        XCTAssertTrue(app.staticTexts["1 R"].waitForExistence(timeout: 5))

        // 日単位で前日に移ると今日のレースは集計から外れ、「今日」で戻る
        let rangeTitle = title.label
        app.buttons["日"].tap()
        let switched = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", rangeTitle), object: title)
        XCTAssertEqual(XCTWaiter.wait(for: [switched], timeout: 5), .completed)
        let todayTitle = title.label
        tapWhenReady(findElement("period-prev-button"))
        XCTAssertNotEqual(title.label, todayTitle)
        XCTAssertTrue(app.staticTexts["0 R"].waitForExistence(timeout: 5))
        tapWhenReady(findElement("today-button"))
        XCTAssertEqual(title.label, todayTitle)
        XCTAssertTrue(app.staticTexts["1 R"].waitForExistence(timeout: 5))

        app.buttons["年"].tap()
        XCTAssertTrue(app.staticTexts["1 R"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testレースを登録して予想と馬券を記録し結果と払戻を後から入力すると収支が集計される() {
        let raceName = "記録テストレース"
        registerRace(raceName)
        recordPrediction(raceName)
        recordBet(raceName)
        recordResult(raceName)
        recordMemo(raceName)
        checkBalance(raceName)
    }

    // MARK: - 買い方

    @MainActor
    func testフォーメーションと流しの買い目を馬番から選んで1枚の馬券にまとめ開き直すと選んだ買い目が残っている() {
        let raceName = "買い方テストレース"
        addRace(name: raceName)
        openRaceDetail(raceName)
        for idx in 1 ... 4 {
            addEntry(horseName: "買い方馬\(idx)")
        }
        openBetForm()
        openSelectionForm()

        // 券種はアプリが定める券種から選ぶだけで、任意の券種名を入れる欄はない
        XCTAssertFalse(app.switches["カスタム券種"].exists)
        XCTAssertFalse(app.textFields["券種名"].exists)
        tapWhenReady(findElement("ticket-type-picker"))
        for name in ["単勝", "複勝", "枠連", "馬連", "ワイド", "馬単", "三連複", "三連単", "枠単", "応援馬券"] {
            XCTAssertTrue(app.buttons[name].waitForExistence(timeout: 5), "\(name) が券種の選択肢にない")
        }
        tapMenuItem("三連単")

        // フォーメーション: 同じ馬が複数の着順に入る組は除くので 1-2-3 と 1-3-2 の 2 点
        tapWhenReady(app.buttons["フォーメーション"])
        tapWhenReady(findElement("formation-leg1-1"))
        tapWhenReady(findElement("formation-leg2-2"))
        tapWhenReady(findElement("formation-leg2-3"))
        tapWhenReady(findElement("formation-leg3-2"))
        tapWhenReady(findElement("formation-leg3-3"))
        XCTAssertTrue(sheetValue("買い目", "1/2,3/2,3").waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(sheetValue("この買い目の購入額", "¥100 × 2点 = ¥200").waitForExistence(timeout: 5))
        commitSelection()

        // 流し: 軸 2 頭を 1 着と 3 着に置き、マルチに切り替えても軸と相手の選択は残る
        openSelectionForm()
        selectTicketType("三連単")
        tapWhenReady(app.buttons["流し"])
        tapWhenReady(app.buttons["軸2頭"])
        tapWhenReady(app.buttons["1・3着"])
        tapWhenReady(findElement("nagashi-axis1-1"))
        tapWhenReady(findElement("nagashi-axis2-2"))
        tapWhenReady(findElement("nagashi-opponent-3"))
        tapWhenReady(findElement("nagashi-opponent-4"))
        XCTAssertTrue(sheetValue("買い目", "1,2>3,4[1・3着流し]").waitForExistence(timeout: 5))
        // 出走馬 4 頭だと金額の行が画面外になり、Form の画面外の行は要素ツリーに現れない
        app.swipeUp()
        XCTAssertTrue(sheetValue("この買い目の購入額", "¥100 × 2点 = ¥200").waitForExistence(timeout: 5))
        app.swipeDown()
        tapWhenReady(app.buttons["マルチ"])
        XCTAssertTrue(sheetValue("買い目", "1,2>3,4[流しマルチ]").waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(sheetValue("この買い目の購入額", "¥100 × 12点 = ¥1,200").waitForExistence(timeout: 5))
        commitSelection()
        XCTAssertTrue(sheetValue("合計購入額", "¥1,400").waitForExistence(timeout: 5))
        saveNewBet(raceName: raceName)

        // 保存した馬券を詳細画面から開き直し、流しの買い目の選択状態が戻ることを確かめる
        tapWhenReady(hittableText("1,2>3,4[流しマルチ]"))
        XCTAssertTrue(app.navigationBars["馬券を編集"].waitForExistence(timeout: 5))
        hittableText("1,2>3,4[流しマルチ]").tap()
        XCTAssertTrue(app.navigationBars["買い目を編集"].waitForExistence(timeout: 5))
        XCTAssertTrue(sheetValue("買い目", "1,2>3,4[流しマルチ]").waitForExistence(timeout: 5))
        app.navigationBars["買い目を編集"].buttons["キャンセル"].tap()
        XCTAssertTrue(app.navigationBars["馬券を編集"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1/2,3/2,3"].exists)
    }

    @MainActor
    func test出走馬を登録する前に買い目を文字で入力し保存した馬券を開き直して編集しても自動保存で失われない() {
        let raceName = "文字入力レース"
        addRace(name: raceName)
        openRaceDetail(raceName)
        openBetForm()

        // 出走馬がなければ買い目を文字で入力する。枠単は順序ありの 2 頭券種なので BOX 3 頭は 6 点
        openSelectionForm()
        selectTicketType("枠単")
        typeSelection("1,2,3[BOX]")
        XCTAssertTrue(sheetValue("この買い目の購入額", "¥100 × 6点 = ¥600").waitForExistence(timeout: 5))
        commitSelection()
        openSelectionForm()
        typeSelection("1-2")
        commitSelection()
        saveNewBet(raceName: raceName)

        // 保存した馬券を開き直し、買い目の行をタップして登録済みの値で編集する
        tapWhenReady(hittableText("1-2"))
        XCTAssertTrue(app.navigationBars["馬券を編集"].waitForExistence(timeout: 5))
        hittableText("1-2").tap()
        XCTAssertTrue(app.navigationBars["買い目を編集"].waitForExistence(timeout: 5))
        let editField = app.textFields["買い目（例: 1-2-3）"]
        XCTAssertEqual(editField.value as? String, "1-2")
        tapWhenReady(editField)
        editField.typeText("-3")
        app.navigationBars["買い目を編集"].buttons["更新"].tap()
        XCTAssertTrue(app.navigationBars["馬券を編集"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1-2-3"].waitForExistence(timeout: 5))

        // 追加直後の記録の一時 ID は自動保存で恒久 ID に変わる。バックグラウンドへの移行で自動保存を走らせても、編集中の入力が残る
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        XCTAssertTrue(app.navigationBars["馬券を編集"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1-2-3"].waitForExistence(timeout: 5))

        app.navigationBars["馬券を編集"].buttons["更新"].tap()
        XCTAssertTrue(app.navigationBars[raceName].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1-2-3"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1,2,3[BOX]"].exists)
    }

    // MARK: - 絞り込みと削除

    @MainActor
    func test登録したレースを条件で絞り込み不要になった出走馬と馬券とレースを削除する() {
        let overseasRace = "凱旋門賞"
        let raceToDelete = "削除するレース"
        addRace(name: overseasRace, venueName: "パリロンシャン")
        addRace(name: raceToDelete)

        // 区分で絞り込む
        tapWhenReady(findElement("filter-button"))
        XCTAssertTrue(app.navigationBars["フィルター"].waitForExistence(timeout: 5))
        tapWhenReady(app.buttons["海外"])
        app.navigationBars["フィルター"].buttons["完了"].tap()
        XCTAssertTrue(app.staticTexts[overseasRace].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[raceToDelete].exists)

        // 競馬場で絞り込む。区分と競馬場の条件は AND で効く
        tapWhenReady(findElement("filter-button"))
        app.navigationBars["フィルター"].buttons["クリア"].tap()
        let tokyo = app.buttons["東京"]
        swipeUpUntilHittable(tokyo)
        tokyo.tap()
        app.navigationBars["フィルター"].buttons["完了"].tap()
        XCTAssertTrue(app.staticTexts["条件に一致するレースがありません"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[overseasRace].exists)
        tapWhenReady(findElement("filter-button"))
        app.navigationBars["フィルター"].buttons["クリア"].tap()
        let longchamp = app.buttons["パリロンシャン"]
        swipeUpUntilHittable(longchamp)
        longchamp.tap()
        app.navigationBars["フィルター"].buttons["完了"].tap()
        XCTAssertTrue(app.staticTexts[overseasRace].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[raceToDelete].exists)

        // 日付範囲の指定をタップすると日付の入力欄が出て、もう一度タップすると消える
        tapWhenReady(findElement("filter-button"))
        app.navigationBars["フィルター"].buttons["クリア"].tap()
        let fromRow = app.buttons["開始日を指定"]
        swipeUpUntilHittable(fromRow)
        fromRow.tap()
        // DatePicker 自体にはラベルが付かず、行の見出しが別の StaticText として公開される
        XCTAssertTrue(app.staticTexts["開始日"].waitForExistence(timeout: 5))
        let toRow = app.buttons["終了日を指定"]
        swipeUpUntilHittable(toRow)
        toRow.tap()
        XCTAssertTrue(app.staticTexts["終了日"].waitForExistence(timeout: 5))
        tapWhenReady(app.buttons["開始日を指定"])
        XCTAssertFalse(app.staticTexts["開始日"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["終了日"].exists)
        app.navigationBars["フィルター"].buttons["クリア"].tap()
        app.navigationBars["フィルター"].buttons["完了"].tap()
        XCTAssertTrue(app.staticTexts[raceToDelete].waitForExistence(timeout: 5))

        // 出走馬と馬券をスワイプで削除する
        openRaceDetail(raceToDelete)
        openBetForm()
        openSelectionForm()
        typeSelection("1-2")
        commitSelection()
        saveNewBet(raceName: raceToDelete)
        app.swipeDown()
        addEntry(horseName: "削除馬")
        XCTAssertTrue(app.staticTexts["出走馬 1頭"].waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["馬券 1枚"].waitForExistence(timeout: 5))
        swipeToDelete(rowLabeled: "1-2")
        XCTAssertTrue(app.staticTexts["馬券 0枚"].waitForExistence(timeout: 5))
        app.swipeDown()
        swipeToDelete(rowLabeled: "削除馬")
        XCTAssertTrue(app.staticTexts["出走馬 0頭"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["削除馬"].exists)

        // レースをスワイプで削除する
        backToRaceList()
        swipeLeftToDelete(rowLabeled: raceToDelete)
        XCTAssertFalse(app.staticTexts[raceToDelete].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts[overseasRace].exists)
    }
}
