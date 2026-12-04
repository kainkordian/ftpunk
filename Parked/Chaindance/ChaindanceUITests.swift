// Preserved XCTest methods: restore inside FTPunkUITests along with its launch helpers.
/*
    // MARK: Chaindance

    /// The explicitly enabled visual preview shows Chaindance; the header menu switches it off and on again.
    func testPixelRideShowsInTheCockpitAndTheMenuTogglesIt() throws {
        launch(scenario: "visual-ramp-threshold")
        XCTAssertTrue(element("ride-visual").waitForExistence(timeout: 20), "The visual preview enables Chaindance")
        XCTAssertTrue(element("ride-visual").label.hasPrefix("Chaindance: threshold effort, level"), "It carries a summary label")
        tap("ride-visual-menu")
        app.buttons["Off"].tap()
        XCTAssertFalse(element("ride-visual").waitForExistence(timeout: 3), "Off: the cockpit shows the metrics only")
        XCTAssertTrue(element("hold-to-finish").exists && element("stop-save").exists, "Controls are unaffected")
        tap("ride-visual-menu")
        app.buttons["Strip"].tap()
        XCTAssertTrue(element("ride-visual").waitForExistence(timeout: 5), "Back on, in the same place")
    }

    /// Workouts show it too, and a paused workout says so.
    func testPixelRideAppearsInWorkoutsAndDescribesAPause() throws {
        launch(scenario: "visual-paused")
        XCTAssertTrue(element("pause-resume").waitForExistence(timeout: 20))
        XCTAssertEqual(element("ride-visual").label, "Chaindance: paused")
    }

    /// With the switch off, a ride starts without it.
    func testPixelRideCanBeOffForARide() throws {
        launch(scenario: "visual-off")
        XCTAssertTrue(element("hold-to-finish").waitForExistence(timeout: 20))
        XCTAssertFalse(element("ride-visual").exists, "Chaindance is off")
    }

    /// The switch lives in Settings → Ride display and in the pre-flight of tests and workouts.
    func testPixelRideSwitchIsInSettingsAndPreflight() throws {
        launch(scenario: "home-not-connected")
        tap("ftp-test")
        XCTAssertTrue(element("pixel-ride-toggle").waitForExistence(timeout: 10), "The test pre-flight offers it")
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["Show Chaindance during rides"]
        scrollTo(toggle)
        XCTAssertTrue(toggle.exists, "Settings → Ride display offers it")
    }

*/
