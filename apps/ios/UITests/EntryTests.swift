import XCTest

final class EntryTests: XCTestCase {
    #if targetEnvironment(simulator)
    @MainActor func testShortcutDestinations() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        for (command, title) in [("create","Nouvel événement"), ("scan","Scanner"),
                                 ("pending","Invités"), ("activity","Activité")] {
            app.launchEnvironment["EVENTY_TEST_SHORTCUT"] = command
            app.launch()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout:30), command)
            switch command {
            case "pending":
                XCTAssertTrue(app.staticTexts["Camille Martin"].firstMatch.waitForExistence(timeout:12))
                XCTAssertFalse(app.staticTexts["Jade Roy"].exists)
            case "activity": XCTAssertTrue(app.buttons["Scans"].firstMatch.isSelected)
            case "scan": XCTAssertTrue(app.staticTexts["Simulation locale"].exists)
            default: XCTAssertTrue(app.buttons["Annuler"].firstMatch.exists)
            }
        }
    }
    #endif

    @MainActor func testHomeCapacityAndShortcuts() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let capacity = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "18 places libres sur 24")).firstMatch
        XCTAssertTrue(capacity.waitForExistence(timeout:30))
        capacity.tap()
        XCTAssertTrue(app.staticTexts["Jade Roy"].firstMatch.waitForExistence(timeout:8))
        XCTAssertFalse(app.staticTexts["Camille Martin"].exists)
        app.tabBars.buttons["Accueil"].tap()
        app.scrollViews.buttons["Invités"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Camille Martin"].firstMatch.waitForExistence(timeout:8))
        app.tabBars.buttons["Accueil"].tap()
        app.scrollViews.buttons["Scanner"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Simulation locale"].waitForExistence(timeout:8))
    }

    @MainActor func testOverviewAndFeedbackSettings() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let calendar = app.buttons["Choisir un événement"].firstMatch
        XCTAssertTrue(calendar.waitForExistence(timeout:30))
        calendar.tap()
        app.buttons["Tous les événements"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Tous les événements"].waitForExistence(timeout:12))
        XCTAssertTrue(app.staticTexts["Entrées enregistrées"].firstMatch.exists)
        XCTAssertTrue(app.buttons["30 jours"].firstMatch.waitForExistence(timeout:5))
        capture("Synthèse")
        app.buttons["Fermer"].firstMatch.tap()
        app.buttons["Réglages"].firstMatch.tap()
        let feedback = app.switches["Retours haptiques"].firstMatch
        XCTAssertTrue(feedback.waitForExistence(timeout:10))
        let intro = app.switches["Vibrations de l’introduction"].firstMatch
        XCTAssertTrue(intro.exists)
        let enabled = feedback.value as? String == "1"
        let thumb = feedback.coordinate(withNormalizedOffset:CGVector(dx:0.91,dy:0.5))
        thumb.tap()
        XCTAssertTrue(intro.wait(for:\.isEnabled, toEqual:!enabled, timeout:5))
        thumb.tap()
        XCTAssertTrue(intro.wait(for:\.isEnabled, toEqual:enabled, timeout:5))
        XCTAssertTrue(app.switches["Sons du scanner"].firstMatch.exists)
    }

    @MainActor func testLongPressPreviews() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        XCTAssertTrue(app.buttons["eventy-intro"].waitForNonExistence(timeout:15))
        let events = app.tabBars.buttons["Événements"]
        XCTAssertTrue(events.waitForExistence(timeout:30))
        events.tap()
        let card = app.buttons["event-card-Nuit Bleue"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout:12))
        card.press(forDuration:1.0)
        let guests = app.buttons["Voir les invités"].firstMatch
        XCTAssertTrue(guests.waitForExistence(timeout:6))
        capture("Raccourcis")
        guests.tap()
        let camille = app.staticTexts["Camille Martin"].firstMatch
        XCTAssertTrue(camille.waitForExistence(timeout:8))
        camille.press(forDuration:1.0)
        let open = app.buttons["Ouvrir la fiche"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout:6))
        open.tap()
        XCTAssertTrue(app.buttons["Accepter et créer le billet"].firstMatch.waitForExistence(timeout:8))
    }

    @MainActor func testPrivateCopyAndPeriods() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let month = app.buttons["30 jours"].firstMatch
        XCTAssertTrue(month.waitForExistence(timeout:30))
        month.tap()
        XCTAssertTrue(month.isSelected)
        app.buttons["Tout"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Tout"].firstMatch.isSelected)
        app.tabBars.buttons["Événements"].tap()
        app.buttons["Actions pour Nuit Bleue"].firstMatch.tap()
        app.buttons["Dupliquer"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Nouvel événement"].waitForExistence(timeout:12))
        XCTAssertTrue(app.textFields.matching(NSPredicate(format:"value == %@", "Nuit Bleue (copie)")).firstMatch.exists)
        XCTAssertEqual(app.switches["Publier l’événement"].firstMatch.value as? String, "0")
        XCTAssertFalse(app.switches["Ouvrir les demandes"].firstMatch.isEnabled)
        app.buttons["Enregistrer"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Actions pour Nuit Bleue (copie)"].firstMatch.waitForExistence(timeout:8))
        app.tabBars.buttons["Accueil"].tap()
        XCTAssertTrue(app.staticTexts["Nuit Bleue (copie)"].waitForExistence(timeout:12))
        XCTAssertTrue(app.staticTexts["BROUILLON"].exists)
        XCTAssertTrue(app.staticTexts["Le Belvédère, Paris"].exists)
        app.tabBars.buttons["Invités"].tap()
        XCTAssertTrue(app.staticTexts["Aucune fiche"].waitForExistence(timeout:12))
    }

    @MainActor func testStudio() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let tab = app.tabBars.buttons["Événements"]
        XCTAssertTrue(tab.waitForExistence(timeout:30))
        tab.tap()
        app.buttons["Créer"].firstMatch.tap()
        let link = app.buttons["cover-editor"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout:12))
        link.tap()
        app.buttons["Cosmos"].firstMatch.tap()
        let saturn = app.buttons["Saturne"].firstMatch
        saturn.tap()
        XCTAssertTrue(saturn.isSelected)
        capture("Couvertures")
        app.swipeUp()
        let lights = app.buttons["Lucioles"].firstMatch
        lights.tap()
        XCTAssertTrue(lights.isSelected)
        app.navigationBars.buttons.firstMatch.tap()
        link.tap()
        XCTAssertTrue(saturn.waitForExistence(timeout:8))
        XCTAssertTrue(saturn.isSelected)
    }

    @MainActor func testProfile() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let tab = app.tabBars.buttons["Invités"]
        XCTAssertTrue(tab.waitForExistence(timeout:30))
        tab.tap()
        app.buttons["Ajouter"].firstMatch.tap()
        for (field, value) in [("Prénom","Lina"),("Nom","Rivage"),("Téléphone","0600000091")] {
            let input = app.textFields[field].firstMatch
            XCTAssertTrue(input.waitForExistence(timeout:10))
            input.tap()
            input.typeText(value)
        }
        app.buttons["Terminé"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Lina Rivage"].firstMatch.waitForExistence(timeout:5))
        app.buttons["VIP"].firstMatch.tap()
        app.buttons["Menthe"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Menthe"].firstMatch.isSelected)
        capture("Profil")
        app.navigationBars.buttons["Enregistrer"].firstMatch.tap()
        XCTAssertTrue(app.textFields["Prénom"].firstMatch.waitForNonExistence(timeout:8))
        XCTAssertTrue(app.staticTexts["Lina Rivage"].firstMatch.waitForExistence(timeout:8))
        app.staticTexts["Lina Rivage"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Badge VIP"].firstMatch.waitForExistence(timeout:8))
    }

    @MainActor func testEntry() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let scanner = app.tabBars.buttons["Scanner"]
        XCTAssertTrue(scanner.waitForExistence(timeout:30))
        XCTAssertTrue(scanner.wait(for:\.isHittable, toEqual:true, timeout:15))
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
        app.buttons["Agrandir le QR"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Augmenter la luminosité"].firstMatch.waitForExistence(timeout:10))
        app.buttons["Augmenter la luminosité"].firstMatch.tap()
        app.buttons["Rétablir la luminosité"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Augmenter la luminosité"].firstMatch.exists)
        app.buttons["Fermer"].firstMatch.tap()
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

    @MainActor func testGuestSiteAndFormSettings() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let edit = app.buttons["Personnaliser le site"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout:30))
        edit.tap()
        let link = app.buttons["Personnaliser le site et le formulaire"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout:10))
        link.tap()
        XCTAssertTrue(app.navigationBars["Site des invités"].waitForExistence(timeout:10))
        XCTAssertTrue(app.switches["Proposer une réponse d’absence"].firstMatch.exists)
        capture("Site des invités")
    }

    @MainActor func testGroupReview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-eventy-demo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let tab = app.tabBars.buttons["Invités"]
        XCTAssertTrue(tab.waitForExistence(timeout:30))
        tab.tap()
        let batch = app.buttons["Traiter les demandes"].firstMatch
        XCTAssertTrue(batch.waitForExistence(timeout:12))
        batch.tap()
        for name in ["Camille Martin", "Noé Simon"] {
            let item = app.buttons.matching(NSPredicate(format:"label CONTAINS %@",name)).firstMatch
            XCTAssertTrue(item.waitForExistence(timeout:8))
            item.tap()
        }
        app.buttons["Accepter"].firstMatch.tap()
        app.buttons["Accepter et créer les billets"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Aucune demande en attente"].firstMatch.waitForExistence(timeout:10))
    }

    @MainActor private func capture(_ name:String) {
        let photo = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        photo.name = name
        photo.lifetime = .keepAlways
        add(photo)
    }
}
