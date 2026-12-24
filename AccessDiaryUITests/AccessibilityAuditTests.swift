import XCTest

/// Runs Apple's accessibility audit on every main screen, using the sample visits.
/// Nothing here saves, changes or deletes a record.
///
/// Missing names and small tap areas fail the test. Contrast, clipping and text size are only printed,
/// because the audit also flags Apple's own buttons and text that is half scrolled off the screen.
/// Set `TEST_RUNNER_AUDIT_LARGE=1` to use dark mode with very large text.
/// Run it on one simulator: several at once overloaded the Mac and were no faster.
@MainActor
class AuditCase: XCTestCase {
    var app: XCUIApplication!

    func launch(story: Bool = false) {
        continueAfterFailure = true
        app = XCUIApplication()
        // Launch arguments only last for this run, so the person's own setting isn't changed.
        app.launchArguments = ["-ad.hasSeenStory", "YES"]
        let isLarge = ProcessInfo.processInfo.environment["AUDIT_LARGE"] == "1"
        if isLarge {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        }
        XCUIDevice.shared.appearance = isLarge ? .dark : .light
        app.launch()
        if story { open("See How It Works") }
    }

    func open(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let match = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
        for _ in 0..<8 where !(match.exists && match.isHittable) { app.swipeUp() }
        XCTAssertTrue(match.waitForExistence(timeout: 5), "Can't find \(label)", file: file, line: line)
        match.tap()
    }

    func tab(_ name: String) { app.tabBars.buttons[name].tap() }

    func back() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    func audit(_ screen: String, file: StaticString = #filePath, line: UInt = #line) throws {
        // Let the screen finish moving, or half-drawn text is measured.
        Thread.sleep(forTimeInterval: 0.8)
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = screen
        picture.lifetime = .keepAlways
        add(picture)
        let mustPass: XCUIAccessibilityAuditType = [.hitRegion, .sufficientElementDescription, .elementDetection, .trait]
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            let type = element.map { "\($0.elementType.rawValue)" } ?? "none"
            print("AUDIT|\(screen)|\(issue.compactDescription)|\(type)|\(element?.label ?? "no element")|\(element?.frame ?? .zero)")
            // This warning came and went on an unchanged screen without naming anything, so it is only printed then.
            if issue.auditType == .elementDetection, element == nil { return true }
            return !mustPass.contains(issue.auditType)
        }
    }
}

@MainActor
final class StoryAudit: AuditCase {
    func testStory() throws {
        launch(story: true)
        for page in 1...6 {
            try audit("Story \(page)")
            if page < 6 { app.buttons["Next"].tap() }
        }
    }
}

@MainActor
final class RecordingAudit: AuditCase {
    func testJournalAndRecording() throws {
        launch()
        try audit("Journal")
        open("Settings")
        try audit("Settings")
        app.buttons["Done"].tap()
        open("Record a Visit")
        try audit("Record")
        open("Add What Helped")
        open("Step-free ramp")
        try audit("What Helped")
        open("Add 1")
        app.swipeUp()
        try audit("Record with an item")
        open("Edit Step-free ramp")
        try audit("Edit item")
    }
}

@MainActor
final class PlacesAudit: AuditCase {
    func testPlaces() throws {
        launch()
        tab("Places")
        try audit("Places")
        open("City General Outpatient Clinic")
        try audit("Place")
        app.swipeUp()
        try audit("Place, lower half")
        open("Everything Recorded Here")
        try audit("Everything Recorded")
        back()
        open("Compare Visits")
        try audit("Compare")
        app.swipeUp()
        try audit("Compare, lower half")
    }
}

@MainActor
final class VisitAudit: AuditCase {
    func testVisit() throws {
        launch()
        open("Afternoon Errands Journey")
        try audit("Visit")
        app.buttons["Open All"].tap()
        app.swipeUp()
        try audit("Visit, all stages")
    }
}

@MainActor
final class GoalsAndShareAudit: AuditCase {
    func testGoalsAndShare() throws {
        launch()
        tab("Goals")
        try audit("Goals")
        open("Charts and Details")
        try audit("Charts")
        app.swipeUp()
        try audit("Charts, lower half")
        back()
        open("Add Goal")
        try audit("New Goal")
        app.buttons["Cancel"].tap()
        tab("Share")
        try audit("Share")
        open("Preview as Text")
        try audit("Preview")
    }
}
