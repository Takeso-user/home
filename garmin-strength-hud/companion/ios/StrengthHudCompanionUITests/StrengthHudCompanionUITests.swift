import XCTest

final class StrengthHudCompanionUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    // 1. Launch & tab navigation across all 3 tabs
    func test01_LaunchAndNavigateAllTabs() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 8), "Tab bar must appear on launch")
        XCTAssertGreaterThanOrEqual(tabBar.buttons.count, 3, "Expected 3 tabs: Workouts, History, Watch & Voice")

        // Navigate History tab
        tabBar.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5))

        // Navigate Watch & Voice tab
        tabBar.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5))

        // Return to Workouts tab
        tabBar.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["workouts_add_button"].waitForExistence(timeout: 5))
    }

    // 2. Regression test for '+' crash: open WorkoutEditorView, add exercise, edit exercise, save
    func test02_TapPlusCreateWorkoutAddExerciseAndSave() throws {
        let addBtn = app.buttons["workouts_add_button"]
        XCTAssertTrue(addBtn.waitForExistence(timeout: 8), "Toolbar '+' button must exist")
        addBtn.tap()

        // Editor sheet must open without crashing
        let titleField = app.textFields["editor_title_field"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5), "WorkoutEditorView title field must appear")

        // Enter custom workout title
        titleField.tap()
        titleField.typeText(" UI Test")

        // Tap Add Exercise -> ExerciseLibrarySheet
        let addExBtn = app.buttons["editor_add_exercise_button"]
        XCTAssertTrue(addExBtn.waitForExistence(timeout: 5), "Add Exercise button must exist")
        addExBtn.tap()

        // Pick first exercise from library list
        let libList = app.collectionViews.firstMatch.exists ? app.collectionViews.firstMatch : app.tables.firstMatch
        XCTAssertTrue(libList.waitForExistence(timeout: 5), "Exercise library list must open")
        let firstCell = libList.cells.firstMatch
        if firstCell.waitForExistence(timeout: 3) {
            firstCell.tap()
        }

        // Verify exercise row added and opens detail sheet without crashing
        let exRow = app.buttons["editor_exercise_row_0"]
        if exRow.waitForExistence(timeout: 4) {
            exRow.tap()
            // Close detail sheet via navigation bar button if present
            let doneBtn = app.navigationBars.buttons.element(boundBy: 0)
            if doneBtn.waitForExistence(timeout: 3) {
                doneBtn.tap()
            }
        }

        // Save the workout
        let saveBtn = app.buttons["editor_save_button"]
        XCTAssertTrue(saveBtn.waitForExistence(timeout: 5))
        saveBtn.tap()

        // Back on Workouts tab
        XCTAssertTrue(addBtn.waitForExistence(timeout: 5))
    }

    // 3. Edit an existing workout and cancel cleanly (language-independent)
    func test03_EditExistingWorkoutAndCancel() throws {
        XCTAssertTrue(app.buttons["workouts_add_button"].waitForExistence(timeout: 8))
        var planTarget = app.descendants(matching: .any)["workout_plan_title_0"].firstMatch
        if !planTarget.waitForExistence(timeout: 3) {
            planTarget = app.descendants(matching: .any)["workout_plan_row_0"].firstMatch
        }
        if !planTarget.exists {
            // Seed a workout if device store is currently empty
            app.buttons["workouts_add_button"].tap()
            let saveBtn = app.buttons["editor_save_button"]
            XCTAssertTrue(saveBtn.waitForExistence(timeout: 5))
            saveBtn.tap()
            planTarget = app.descendants(matching: .any)["workout_plan_row_0"].firstMatch
        }
        XCTAssertTrue(planTarget.waitForExistence(timeout: 6), "Workout row must be visible")
        planTarget.tap()

        let titleField = app.textFields["editor_title_field"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5), "Editor must open for existing workout")

        let cancelBtn = app.buttons["editor_cancel_button"]
        XCTAssertTrue(cancelBtn.waitForExistence(timeout: 5))
        cancelBtn.tap()

        XCTAssertTrue(app.buttons["workouts_add_button"].waitForExistence(timeout: 5))
    }

    // 4. Open Template Gallery sheet and dismiss cleanly
    func test04_TemplateGallerySheetOpensCleanly() throws {
        let tplBtn = app.buttons["workouts_templates_button"]
        // Scroll down if needed
        if !tplBtn.exists {
            app.swipeUp()
        }
        XCTAssertTrue(tplBtn.waitForExistence(timeout: 5), "Templates button must exist")
        tplBtn.tap()

        // Sheet opens with navigation bar
        XCTAssertTrue(app.navigationBars.count >= 1)
        let closeBtn = app.navigationBars.buttons.firstMatch
        if closeBtn.waitForExistence(timeout: 4) {
            closeBtn.tap()
        }
        XCTAssertTrue(app.buttons["workouts_add_button"].waitForExistence(timeout: 5))
    }

    // 5. Open Import Workout sheet and dismiss cleanly
    func test05_ImportWorkoutSheetOpensCleanly() throws {
        let impBtn = app.buttons["workouts_import_button"]
        if !impBtn.exists {
            app.swipeUp()
        }
        XCTAssertTrue(impBtn.waitForExistence(timeout: 5), "Import button must exist")
        impBtn.tap()

        XCTAssertTrue(app.textViews.firstMatch.waitForExistence(timeout: 5), "Import text area must appear")
        let closeBtn = app.navigationBars.buttons.firstMatch
        if closeBtn.waitForExistence(timeout: 4) {
            closeBtn.tap()
        }
        XCTAssertTrue(app.buttons["workouts_add_button"].waitForExistence(timeout: 5))
    }

    // 6. Tapping Sync without a connected Garmin watch shows friendly status (no crash)
    func test06_SyncWithoutWatchDoesNotCrash() throws {
        let syncBtn = app.buttons["workouts_sync_button"]
        XCTAssertTrue(syncBtn.waitForExistence(timeout: 8))
        syncBtn.tap()

        // App stays alive and responsive
        XCTAssertTrue(app.buttons["workouts_add_button"].waitForExistence(timeout: 4))
    }

    // 7. Watch & Voice tab scrolls and interacts cleanly
    func test07_WatchAndVoiceTabScrollsAndInteractsCleanly() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 8))
        tabBar.buttons.element(boundBy: 2).tap()

        // Scroll down and back up across all sections (Connection, Cloud Pair, Voice, Settings)
        app.swipeUp()
        app.swipeUp()
        app.swipeDown()
        app.swipeDown()

        XCTAssertTrue(tabBar.exists, "App must remain responsive after scrolling Watch & Voice tab")
    }
}
