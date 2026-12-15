import XCTest

final class EntryTests: XCTestCase {
    @MainActor func testEntry() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let scanner = app.tabBars.buttons["Scanner"]
        XCTAssertTrue(scanner.waitForExistence(timeout:30))
        capture("Accueil")
        app.tabBars.buttons["Événements"].tap()
        XCTAssertTrue(app.buttons["Créer"].firstMatch.waitForExistence(timeout:10) || app.navigationBars["Événements"].exists)
        capture("Événements")
        app.tabBars.buttons["Activité"].tap()
        XCTAssertTrue(app.navigationBars["Activité"].waitForExistence(timeout:10))
        capture("Activité")
        app.tabBars.buttons["Invités"].tap()
        let first = app.staticTexts["Camille Martin"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout:10))
        capture("Invités")
        first.tap()
        let accept = app.buttons["Accepter et créer le billet"].firstMatch
        XCTAssertTrue(accept.waitForExistence(timeout:10))
        accept.tap()
        let confirm = app.sheets.buttons["Accepter et créer le billet"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout:10))
        confirm.tap()
        XCTAssertTrue(app.buttons["Agrandir le QR"].firstMatch.waitForExistence(timeout:10))
        capture("Billet")
        scanner.tap()
        let demo = app.buttons["simulate-Camille"].firstMatch
        XCTAssertTrue(demo.waitForExistence(timeout:10))
        demo.tap()
        XCTAssertTrue(app.staticTexts["Accès autorisé"].waitForExistence(timeout:10))
        capture("Entrée")
        app.buttons["Scan suivant"].tap()
        demo.tap()
        XCTAssertTrue(app.staticTexts["Déjà utilisé"].waitForExistence(timeout:10))
        capture("Doublon")
    }

    @MainActor private func capture(_ name:String) {
        let photo = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        photo.name = name
        photo.lifetime = .keepAlways
        add(photo)
    }
}
