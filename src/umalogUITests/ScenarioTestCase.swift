//
//  ScenarioTestCase.swift
//  umalogUITests
//
//  Created by neko3cs on 2026/06/19.
//

import XCTest

/// シナリオテストの共通の起動と操作。アプリをインメモリのストアで起動し、業務の流れに沿って画面を操作する。
class UIテストケース: XCTestCase {
    /// 操作するアプリ。
    var app: XCUIApplication!

    /// 起動時に渡す引数。`--UITesting` でインメモリのストアを使う。
    var launchArguments: [String] {
        ["--UITesting"]
    }

    /// 縦向きでアプリを起動する。
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        app.launchArguments = launchArguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        // 並列実行の Simulator 複製では起動直後のレイアウトが遅れ、ツールバーの要素の位置が定まる前に触ると失敗するため、最初の画面を待つ
        XCTAssertTrue(app.navigationBars["Umalog"].waitForExistence(timeout: 15))
    }

    /// アプリを終了する。
    override func tearDownWithError() throws {
        app.terminate()
        app = nil
    }

    // MARK: - 要素の検索と操作

    /// 識別子で要素を探す。List 内のボタンは button 以外の種類で公開されることがあるため、種類を問わず探す。
    /// - Parameter identifier: アクセシビリティ識別子。
    /// - Returns: 最初に一致した要素。
    func findElement(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// 要素がタップできるようになるのを待ってタップする。
    /// - Note: List 内の要素はレイアウト完了前にタップすると "Invalid frame dimension" 警告が出るため isHittable を待つ。
    /// - Parameters:
    ///   - element: タップする要素。
    ///   - timeout: 待つ秒数。
    func tapWhenReady(_ element: XCUIElement, timeout: TimeInterval = 5) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(element) が表示されない")
        // 画面遷移のアニメーション中に isHittable を調べると、位置が定まらず失敗として記録されるため、先に枠が決まるのを待つ
        let laidOut = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in element.exists && !element.frame.isEmpty }, object: nil,
        )
        _ = XCTWaiter.wait(for: [laidOut], timeout: timeout)
        let hittable = NSPredicate(format: "isHittable == true")
        let expectation = XCTNSPredicateExpectation(predicate: hittable, object: element)
        _ = XCTWaiter.wait(for: [expectation], timeout: timeout)
        element.tap()
    }

    /// 要素がタップできる位置に来るまで上へスワイプする。
    /// - Parameter element: 表示させたい要素。
    func swipeUpUntilHittable(_ element: XCUIElement) {
        for _ in 0 ..< 15 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "\(element) が表示されない")
    }

    /// 前面のシートなど、画面上で触れる要素のうち最後のものを返す。シートの背後にも同じ文字列が残るため。
    /// - Parameter label: 探す文字列。
    /// - Returns: 触れる要素。見つからなければ最初の要素。
    func hittableText(_ label: String) -> XCUIElement {
        let texts = app.staticTexts.matching(identifier: label)
        XCTAssertTrue(texts.firstMatch.waitForExistence(timeout: 5), "\(label) が表示されない")
        return texts.allElementsBoundByIndex.last(where: \.isHittable) ?? texts.firstMatch
    }

    /// 入力シートの `LabeledContent` 行。ラベルと値が「ラベル, 値」の 1 要素として公開される。
    /// - Parameters:
    ///   - label: 行のラベル。
    ///   - value: 行の値。
    /// - Returns: 行の要素。
    func sheetValue(_ label: String, _ value: String) -> XCUIElement {
        app.staticTexts["\(label), \(value)"]
    }

    /// 数字キーボードの上に出る「完了」でキーボードを閉じ、閉じたことを確かめる。
    func closeNumberPad() {
        let doneButton = findElement("keyboard-done")
        tapWhenReady(doneButton)
        let keyboardGone = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"), object: app.keyboards.firstMatch,
        )
        XCTAssertEqual(XCTWaiter.wait(for: [keyboardGone], timeout: 5), .completed)
    }

    /// 行を左にスワイプして削除ボタンを押す。
    /// - Note: 文字列要素の中心から `swipeLeft()` すると移動距離が足りず、左端まで引くとフルスワイプで削除ボタンを出さずに消えるため、
    ///   行の右寄りから削除ボタンが出る程度までドラッグする。合成ジェスチャーは不発や即座に閉じることがあるため、出現を検知した時点ですぐタップする。
    /// - Parameter label: 削除する行に表示されている文字列。
    func swipeToDelete(rowLabeled label: String) {
        let row = hittableText(label)
        let deleteButton = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Delete' OR label == '削除'"))
            .firstMatch
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: 360, dy: row.frame.midY))
        let end = origin.withOffset(CGVector(dx: 220, dy: row.frame.midY))
        var revealed = false
        for _ in 0 ..< 3 {
            start.press(forDuration: 0.05, thenDragTo: end)
            if deleteButton.waitForExistence(timeout: 2) {
                revealed = true
                break
            }
        }
        XCTAssertTrue(revealed, "\(label) の削除ボタンが出ない")
        deleteButton.tap()
    }

    // MARK: - タブ

    /// タブを切り替え、その画面が開いたことを確かめる。
    /// - Parameters:
    ///   - tab: タブの名前。
    ///   - title: 開く画面のナビゲーションタイトル。
    func openTab(_ tab: String, title: String) {
        app.tabBars.firstMatch.buttons[tab].tap()
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
    }

    // MARK: - レース

    /// レース一覧の + メニューから「手入力で追加」を選び、レース追加フォームを開く。
    func openAddRaceForm() {
        tapWhenReady(findElement("add-race-button"))
        tapWhenReady(findElement("add-race-manual-button"))
        XCTAssertTrue(app.navigationBars["レースを追加"].waitForExistence(timeout: 5))
    }

    /// レース追加フォームで競馬場を選ぶ。
    /// - Parameter venueName: 競馬場名。
    func selectVenue(_ venueName: String) {
        tapWhenReady(findElement("venue-picker"))
        XCTAssertTrue(app.navigationBars["競馬場"].waitForExistence(timeout: 5))
        let venue = app.buttons[venueName]
        swipeUpUntilHittable(venue)
        venue.tap()
        XCTAssertTrue(app.navigationBars["レースを追加"].waitForExistence(timeout: 5))
    }

    /// 開催日が今日のレースを 1 件追加し、レース一覧に戻る。
    /// - Parameters:
    ///   - name: レース名。
    ///   - venueName: 競馬場名。nil なら競馬場を選ばない。
    func addRace(name: String, venueName: String? = nil) {
        openAddRaceForm()
        let raceNameField = app.textFields["レース名（任意）"]
        tapWhenReady(raceNameField)
        raceNameField.typeText(name)
        if let venueName {
            selectVenue(venueName)
        }
        app.navigationBars["レースを追加"].buttons["追加"].tap()
        XCTAssertTrue(app.navigationBars["Umalog"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
    }

    /// レース一覧からレースの詳細画面を開く。
    /// - Parameter name: レース名。
    func openRaceDetail(_ name: String) {
        tapWhenReady(app.staticTexts[name])
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 5))
    }

    /// 詳細画面からレース一覧に戻る。
    func backToRaceList() {
        app.navigationBars.firstMatch.buttons["Umalog"].tap()
        XCTAssertTrue(app.navigationBars["Umalog"].waitForExistence(timeout: 5))
    }

    // MARK: - 出走馬・馬券

    /// 詳細画面から出走馬を 1 頭追加する。馬番は登録済みの最大馬番 + 1 で自動採番される。
    /// - Parameter horseName: 馬名。
    func addEntry(horseName: String) {
        tapWhenReady(findElement("add-entry-button"))
        XCTAssertTrue(app.navigationBars["出走馬を追加"].waitForExistence(timeout: 5))
        let horseNameField = app.textFields["馬名"]
        tapWhenReady(horseNameField)
        horseNameField.typeText(horseName)
        app.navigationBars["出走馬を追加"].buttons["追加"].tap()
        XCTAssertTrue(app.staticTexts[horseName].waitForExistence(timeout: 10))
    }

    /// 詳細画面から馬券追加フォームを開く。
    func openBetForm() {
        app.swipeUp()
        tapWhenReady(findElement("add-bet-button"))
        XCTAssertTrue(app.navigationBars["馬券を追加"].waitForExistence(timeout: 5))
    }

    /// 馬券フォームから買い目入力シートを開く。
    func openSelectionForm() {
        app.buttons["買い目を追加"].tap()
        XCTAssertTrue(app.navigationBars["買い目を追加"].waitForExistence(timeout: 5))
    }

    /// 買い目入力シートで券種を選ぶ。
    /// - Parameter name: 券種名。
    func selectTicketType(_ name: String) {
        tapWhenReady(findElement("ticket-type-picker"))
        tapMenuItem(name)
    }

    /// 開いたメニューの項目をタップする。
    /// - Note: メニューの表示アニメーション中は項目の位置が定まらず、同じ名前の要素が背後に残ることもあるため、触れる項目が現れるまで待つ。
    /// - Parameter name: 項目の名前。
    func tapMenuItem(_ name: String) {
        let items = app.buttons.matching(identifier: name)
        // 要素を介したタップは直前に位置を取り直し、項目が見えていても取得に失敗することがある。
        // 表示アニメーションが終わって動かなくなった位置を控え、アプリの左上を基準にした座標でタップする
        var previousFrame: CGRect?
        var settledFrame: CGRect?
        let settled = NSPredicate { _, _ in
            let item = items.allElementsBoundByIndex.first { $0.exists && !$0.frame.isEmpty && $0.isHittable }
            let frame = item?.frame
            settledFrame = frame == previousFrame ? frame : nil
            previousFrame = frame
            return settledFrame != nil
        }
        let appeared = XCTNSPredicateExpectation(predicate: settled, object: nil)
        _ = XCTWaiter.wait(for: [appeared], timeout: 10)
        guard let settledFrame else {
            XCTFail("\(name) をタップできない")
            return
        }
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: settledFrame.midX, dy: settledFrame.midY))
            .tap()
    }

    /// 出走馬が未登録の買い目入力シートで、買い目を文字で入力する。
    /// - Parameter selection: 買い目。
    func typeSelection(_ selection: String) {
        let field = app.textFields["買い目（例: 1-2-3）"]
        tapWhenReady(field)
        field.typeText(selection)
    }

    /// 買い目入力シートの「追加」で買い目を確定し、馬券フォームに戻る。
    func commitSelection() {
        app.navigationBars["買い目を追加"].buttons["追加"].tap()
        XCTAssertTrue(app.navigationBars["馬券を追加"].waitForExistence(timeout: 5))
    }

    /// 馬券フォームの「追加」で馬券を保存し、詳細画面に戻る。
    /// - Parameter raceName: 詳細画面のレース名。
    func saveNewBet(raceName: String) {
        app.navigationBars["馬券を追加"].buttons["追加"].tap()
        XCTAssertTrue(app.navigationBars[raceName].waitForExistence(timeout: 5))
    }

    // MARK: - バックアップ

    /// 設定タブから ZIP バックアップを書き出し、完了のダイアログを閉じる。
    /// - Note: `--UITestingSkipDocumentPicker` で起動していること。
    func exportZipBackup() {
        openTab("設定", title: "設定")
        tapWhenReady(app.buttons["ZIPバックアップ"])
        let savedAlert = app.alerts["バックアップ完了"]
        XCTAssertTrue(savedAlert.waitForExistence(timeout: 10))
        savedAlert.buttons["OK"].tap()
    }

    /// 設定タブで「ZIPから復元」をタップし、復元の確認ダイアログを返す。
    /// - Note: `--UITestingSkipDocumentPicker` で起動していること。
    /// - Returns: 表示された「データを復元」ダイアログ。
    func openRestoreConfirm() -> XCUIElement {
        openTab("設定", title: "設定")
        tapWhenReady(app.buttons["ZIPから復元"])
        let confirmAlert = app.alerts["データを復元"]
        XCTAssertTrue(confirmAlert.waitForExistence(timeout: 10))
        return confirmAlert
    }

    /// 直前に書き出した ZIP バックアップから復元し、完了のダイアログを閉じる。
    /// - Note: `--UITestingSkipDocumentPicker` で起動していること。
    func restoreLastBackup() {
        openRestoreConfirm().buttons["復元"].tap()
        let restoredAlert = app.alerts["復元完了"]
        XCTAssertTrue(restoredAlert.waitForExistence(timeout: 10))
        restoredAlert.buttons["OK"].tap()
    }
}
