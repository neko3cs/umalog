//
//  RaceImportScenarioTests.swift
//  umalogUITests
//
//  Created by neko3cs on 2026/10/28.
//

import XCTest

/// 業務フロー「AI を用いたレース・出走馬の取り込みと更新」。AI 向けプロンプトをコピーし、AI が出力した JSON を貼り付けて、
/// 検証・差分の確認を経てレースを登録・更新する。
final class AIを用いたレースの取り込みと更新Test: UIテストケース {
    /// 取り込むレース名。
    private let raceName = "取込テスト"

    /// 出走馬 1 頭分の JSON。
    /// - Parameters:
    ///   - number: 馬番。
    ///   - name: 馬名。
    ///   - mark: 予想印。
    /// - Returns: JSON のオブジェクト。
    private func entryJSON(_ number: Int, _ name: String, mark: String) -> String {
        "{\"horseNumber\":\(number),\"horseName\":\"\(name)\",\"jockeyName\":\"騎手\",\"trainerName\":\"\",\"mark\":\"\(mark)\"}"
    }

    /// AI が出力する形式の JSON。
    /// - Parameters:
    ///   - raceNumber: レース番号。
    ///   - entries: 出走馬の JSON。
    /// - Returns: 1 レース分の JSON。
    private func importJSON(raceNumber: Int = 11, entries: [String]) -> String {
        "{\"schemaVersion\":1,\"race\":{\"date\":\"2026-10-25\",\"venue\":\"東京\",\"raceNumber\":\(raceNumber),"
            + "\"raceName\":\"\(raceName)\",\"distance\":2000,\"trackType\":\"turf\",\"trackCondition\":\"良\","
            + "\"grade\":\"G1\",\"firstPlaceHorseNumber\":0,\"secondPlaceHorseNumber\":0,\"thirdPlaceHorseNumber\":0},"
            + "\"entries\":[\(entries.joined(separator: ","))]}"
    }

    /// レース一覧の + メニューから取り込み画面を開く。
    private func openImportFromList() {
        XCTAssertTrue(app.navigationBars["Umalog"].waitForExistence(timeout: 5))
        tapWhenReady(findElement("add-race-button"))
        tapWhenReady(findElement("import-race-button"))
        XCTAssertTrue(app.navigationBars["JSONで取り込み"].waitForExistence(timeout: 5))
    }

    /// 取り込んだレースの詳細を開き、編集メニューから「JSONで更新」を開く。
    private func openImportFromDetail() {
        openRaceDetail(raceName)
        tapWhenReady(findElement("race-edit-menu"))
        tapWhenReady(findElement("import-update-button"))
        XCTAssertTrue(app.navigationBars["JSONで更新"].waitForExistence(timeout: 5))
    }

    /// 利用者と同じく、AI の出力をクリップボードからペーストボタンで貼り付けて確認する。
    /// - Parameter json: 貼り付ける JSON。
    private func pasteAndCheck(_ json: String) {
        UIPasteboard.general.string = json
        tapWhenReady(app.buttons["Paste"])
        tapWhenReady(findElement("import-check-button"))
    }

    /// 取り込み画面の行の読み上げラベル。
    /// - Parameter identifier: 行の識別子。
    /// - Returns: 行のラベル。
    private func label(_ identifier: String) -> String {
        let element = findElement(identifier)
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(identifier) が表示されない")
        return element.label
    }

    /// コピーしたことを知らせるダイアログを確かめて閉じる。
    /// - Parameter message: ダイアログの本文。
    private func dismissCopiedAlert(_ message: String) {
        let copied = app.alerts["コピーしました"]
        XCTAssertTrue(copied.waitForExistence(timeout: 5))
        XCTAssertTrue(copied.staticTexts[message].exists)
        copied.buttons["OK"].tap()
    }

    /// 取り込み画面をキャンセルし、レースが登録されていないことを確かめる。
    private func cancelImportWithoutSaving() {
        tapWhenReady(findElement("import-cancel-button"))
        XCTAssertTrue(app.navigationBars["Umalog"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[raceName].waitForExistence(timeout: 2))
    }

    @MainActor
    func testAIの出力に不正な値があれば原因を示して何も保存せず直したJSONを確認して保存するとレースと出走馬が登録される() {
        // AI 向けプロンプトをコピーする
        openImportFromList()
        tapWhenReady(findElement("copy-import-prompt-button"))
        dismissCopiedAlert("AI 向けプロンプトをコピーしました。AI に貼り付けて、予想を JSON で出力してもらってください。")

        // 不正な印は原因のフィールドを示して止まり、エラー内容を AI に渡すためにコピーできる
        pasteAndCheck(importJSON(entries: [entryJSON(1, "取込ウマA", mark: "★")]))
        XCTAssertTrue(label("import-error-text").contains("entries[0].mark"))
        XCTAssertFalse(findElement("import-save-button").exists)
        tapWhenReady(findElement("copy-import-error-button"))
        dismissCopiedAlert("エラー内容をコピーしました。AI に貼り付けて、JSON を直してもらってください。")
        cancelImportWithoutSaving()

        // 直した JSON は差分のプレビューが出るが、キャンセルすれば何も保存されない
        openImportFromList()
        pasteAndCheck(importJSON(entries: [entryJSON(1, "取込ウマA", mark: "◎"), entryJSON(2, "取込ウマB", mark: "")]))
        XCTAssertTrue(label("import-race-status").contains("新規作成"))
        XCTAssertTrue(label("import-entry-1").contains("新規作成"))
        cancelImportWithoutSaving()

        // 確定すると保存される
        openImportFromList()
        pasteAndCheck(importJSON(entries: [entryJSON(1, "取込ウマA", mark: "◎"), entryJSON(2, "取込ウマB", mark: "")]))
        tapWhenReady(findElement("import-save-button"))
        XCTAssertTrue(app.navigationBars["Umalog"].waitForExistence(timeout: 5))
        openRaceDetail(raceName)
        XCTAssertTrue(app.staticTexts["取込ウマA"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["取込ウマB"].exists)
        XCTAssertTrue(app.staticTexts["◎"].exists)
    }

    @MainActor
    func test登録済みのレースは一覧から取り込めず詳細から更新すると開いているレースに差分だけが反映される() {
        openImportFromList()
        pasteAndCheck(importJSON(entries: [entryJSON(1, "取込ウマA", mark: "◎"), entryJSON(2, "取込ウマB", mark: "")]))
        tapWhenReady(findElement("import-save-button"))
        XCTAssertTrue(app.navigationBars["Umalog"].waitForExistence(timeout: 5))

        // 一覧からは、同じレースを二重に登録できない。改行を含む長い JSON でもエラーが画面内に出る
        openImportFromList()
        let entries = (1 ... 12).map { entryJSON($0, "Horse\($0)", mark: "") }
        pasteAndCheck(importJSON(entries: entries).replacingOccurrences(of: ",", with: ",\n"))
        let error = findElement("import-error-text")
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertTrue(error.label.contains("既に登録されています"))
        XCTAssertTrue(error.isHittable, "エラーが画面外に表示されている")
        XCTAssertFalse(findElement("import-save-button").exists)
        tapWhenReady(findElement("import-cancel-button"))

        // 詳細の「JSONで更新」では、レース番号が違う JSON でも開いているレースの差分として更新する
        openImportFromDetail()
        pasteAndCheck(importJSON(
            raceNumber: 10,
            entries: [entryJSON(1, "取込ウマA", mark: "○"), entryJSON(3, "取込ウマC", mark: "▲")],
        ))
        XCTAssertTrue(label("import-race-status").contains("R11"))
        XCTAssertTrue(label("import-race-status").contains("変更なし"))
        XCTAssertTrue(label("import-entry-1").contains("印: ◎ → ○"))
        XCTAssertTrue(label("import-entry-2").contains("削除"))
        XCTAssertTrue(label("import-entry-3").contains("新規作成"))

        tapWhenReady(findElement("import-save-button"))
        XCTAssertTrue(app.navigationBars[raceName].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["取込ウマC"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["取込ウマB"].exists)
        XCTAssertTrue(app.staticTexts["○"].exists)
        XCTAssertTrue(app.staticTexts["▲"].exists)
        XCTAssertTrue(app.staticTexts["レース番号, R11"].exists)

        backToRaceList()
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", raceName)).count, 1)
    }
}
