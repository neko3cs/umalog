//
//  BackupScenarioTests.swift
//  umalogUITests
//
//  Created by neko3cs on 2026/11/30.
//

import XCTest

/// 業務フロー「バックアップの作成と復元」。設定画面から ZIP を書き出し、データの初期化や記録の追加のあとで、
/// 置き換えの承認を経てバックアップ時点の記録に戻す。
/// - Note: システムのファイル選択画面は並列実行の Simulator 複製ではファイルのタップが効かず安定しないため、
///   `--UITestingSkipDocumentPicker` で飛ばして一時ディレクトリの ZIP を読み書きする。ファイル選択画面の開閉は
///   `バックアップの保存先選択Test`、選んだ後の処理はユニットテストで確かめる。
final class バックアップの作成と復元Test: UIテストケース {
    /// ファイル選択画面を飛ばして起動する。
    override var launchArguments: [String] {
        ["--UITesting", "--UITestingSkipDocumentPicker"]
    }

    /// 設定画面の「データを初期化」で、確認ダイアログの指定したボタンを押す。
    /// - Parameter button: 押すボタン。
    private func confirmDataReset(_ button: String) {
        openTab("設定", title: "設定")
        tapWhenReady(findElement("reset-all-data-button"))
        let resetAlert = app.alerts["データを初期化"]
        XCTAssertTrue(resetAlert.waitForExistence(timeout: 5))
        resetAlert.buttons[button].tap()
        XCTAssertFalse(resetAlert.waitForExistence(timeout: 2))
    }

    @MainActor
    func test書き出したバックアップから復元すると初期化や追加のあとでもバックアップ時点の記録に戻る() {
        addRace(name: "バックアップ前レース")

        // 設定画面には競馬場・券種の管理項目がなく、利用しているパッケージのライセンスを確かめられる
        openTab("設定", title: "設定")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH '競馬場'")).firstMatch.exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH '券種'")).firstMatch.exists)
        tapWhenReady(findElement("licenses-link"))
        XCTAssertTrue(app.navigationBars["ライセンス"].waitForExistence(timeout: 5))
        tapWhenReady(app.staticTexts["swift-markdown-ui"])
        XCTAssertTrue(app.navigationBars["swift-markdown-ui"].waitForExistence(timeout: 5))
        app.navigationBars["swift-markdown-ui"].buttons["ライセンス"].tap()
        app.navigationBars["ライセンス"].buttons["設定"].tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForExistence(timeout: 5))

        exportZipBackup()

        // 置き換えの確認でキャンセルすると、記録は変わらない
        openTab("レース", title: "Umalog")
        addRace(name: "バックアップ後レース")
        openRestoreConfirm().buttons["キャンセル"].tap()
        openTab("レース", title: "Umalog")
        XCTAssertTrue(app.staticTexts["バックアップ前レース"].exists)
        XCTAssertTrue(app.staticTexts["バックアップ後レース"].exists)

        // 承認すると、バックアップ時点の記録に置き換わる
        restoreLastBackup()
        openTab("レース", title: "Umalog")
        XCTAssertTrue(app.staticTexts["バックアップ前レース"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["バックアップ後レース"].exists)

        // データの初期化は確認でキャンセルすれば何も消さず、承認するとすべてのレースを消す
        confirmDataReset("キャンセル")
        openTab("レース", title: "Umalog")
        XCTAssertTrue(app.staticTexts["バックアップ前レース"].exists)
        confirmDataReset("初期化")
        let resetDone = app.alerts["初期化完了"]
        XCTAssertTrue(resetDone.waitForExistence(timeout: 5))
        resetDone.buttons["OK"].tap()
        openTab("レース", title: "Umalog")
        XCTAssertTrue(app.staticTexts["レースがありません"].waitForExistence(timeout: 5))

        // 初期化のあとでも、書き出しておいたバックアップから記録を戻せる
        restoreLastBackup()
        openTab("レース", title: "Umalog")
        XCTAssertTrue(app.staticTexts["バックアップ前レース"].waitForExistence(timeout: 5))
    }
}

/// 設定画面からシステムのファイル選択画面を開き、キャンセルで設定画面に戻る。
/// - Note: ファイル選択画面の中の操作は自動では確かめない（`バックアップの作成と復元Test` を参照）。
final class バックアップの保存先選択Test: UIテストケース {
    /// ファイル選択画面のキャンセルボタン。言語設定で表記が変わり、保存先の選択では Other 要素として公開されるため、種類を問わず両方の表記で探す。
    private var pickerCancelButton: XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Cancel' OR label == 'キャンセル'"))
            .firstMatch
    }

    /// ファイル選択画面をキャンセルし、設定画面に戻ったことを確かめる。
    /// - Note: 閉じたあとも画面外の要素がしばらく要素ツリーに残り、その間に設定画面のボタンに触ると位置が定まらず失敗する。
    ///   このため、1 つのテストではファイル選択画面を 1 度だけ開く。
    private func cancelPicker() {
        XCTAssertTrue(pickerCancelButton.waitForExistence(timeout: pickerTimeout))
        pickerCancelButton.tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForExistence(timeout: 10))
    }

    /// ファイル選択画面が開くまで待つ秒数。GitHub Actions のランナーでは、白いシートのまま約 20 秒止まってから表示されたことがある。
    private let pickerTimeout: TimeInterval = 45

    @MainActor
    func testバックアップの保存先の選択画面を開いてキャンセルすると何も書き出さずに設定画面に戻る() {
        openTab("設定", title: "設定")
        tapWhenReady(app.buttons["ZIPバックアップ"])
        cancelPicker()
        XCTAssertFalse(app.alerts["バックアップエラー"].exists)
        XCTAssertFalse(app.alerts["バックアップ完了"].exists)
    }

    @MainActor
    func test復元するファイルの選択画面を開いてキャンセルすると何も置き換えずに設定画面に戻る() {
        openTab("設定", title: "設定")
        tapWhenReady(app.buttons["ZIPから復元"])
        cancelPicker()
        XCTAssertFalse(app.alerts["データを復元"].exists)
    }
}

/// 暦法の違う端末で ZIP を書き出して復元しても、レースの開催日が変わらないことを確かめる。
/// - Note: 暦法はアプリの中から切り替えられないため、`-AppleLocale` を変えてアプリを起動し直す。
///   ストアはメモリ上なので起動し直すと空になり、復元は一時ディレクトリに残った直前の書き出しを使う
///   （復元側は `--UITestingKeepBackup` で、起動時に ZIP を消さないようにする）。
///   期待する開催日は、復元する側の端末で今日のレースを追加して表示された日付見出しにする。
final class 暦法の違う端末でのバックアップと復元Test: UIテストケース {
    /// アプリはテストの中でロケールを指定して起動するので、ここでは起動しない。
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
    }

    /// 指定したロケールでアプリを起動し直す。
    /// - Parameters:
    ///   - locale: `-AppleLocale` に渡すロケール識別子（暦法を `@calendar=` で指定する）。
    ///   - keepsBackup: 前に書き出した ZIP を起動時に消さずに残すか。
    private func relaunch(locale: String, keepsBackup: Bool) {
        if app.state != .notRunning {
            app.terminate()
        }
        app.launchArguments = ["--UITesting", "--UITestingSkipDocumentPicker", "-AppleLocale", locale]
            + (keepsBackup ? ["--UITestingKeepBackup"] : [])
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        XCTAssertTrue(app.navigationBars["Umalog"].waitForExistence(timeout: 15))
    }

    /// `exportLocale` の端末で今日のレースを書き出し、`restoreLocale` の端末で復元して、開催日が今日のままか確かめる。
    /// - Parameters:
    ///   - exportLocale: 書き出す端末のロケール識別子。
    ///   - restoreLocale: 復元する端末のロケール識別子。
    /// - Throws: 書き出しと期待値の取得のあいだに日付が変わったら `XCTSkip`（「今日」がずれて比べられないため）。
    private func assertRaceDateSurvives(exportLocale: String, restoreLocale: String) throws {
        let exportDay = Calendar.current.startOfDay(for: Date())
        relaunch(locale: exportLocale, keepsBackup: false)
        addRace(name: "書き出したレース")
        exportZipBackup()

        relaunch(locale: restoreLocale, keepsBackup: true)
        addRace(name: "復元先で追加したレース")
        let header = findElement("race-date-header")
        XCTAssertTrue(header.waitForExistence(timeout: 5))
        let today = header.label
        try XCTSkipIf(Calendar.current.startOfDay(for: Date()) != exportDay, "テスト中に日付が変わったため比べられない")

        restoreLastBackup()

        openTab("レース", title: "Umalog")
        XCTAssertTrue(app.staticTexts["書き出したレース"].waitForExistence(timeout: 5))
        XCTAssertEqual(findElement("race-date-header").label, today)
    }

    @MainActor
    func test和暦で書き出したバックアップを仏暦の端末で復元しても開催日が変わらない() throws {
        try assertRaceDateSurvives(exportLocale: "ja_JP@calendar=japanese", restoreLocale: "ja_JP@calendar=buddhist")
    }

    @MainActor
    func test仏暦で書き出したバックアップを和暦の端末で復元しても開催日が変わらない() throws {
        try assertRaceDateSurvives(exportLocale: "ja_JP@calendar=buddhist", restoreLocale: "ja_JP@calendar=japanese")
    }
}
