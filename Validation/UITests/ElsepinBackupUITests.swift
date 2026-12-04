import XCTest
import UniformTypeIdentifiers
import UIKit

final class ElsepinBackupUITests: XCTestCase {
    private var app: XCUIApplication!
    private var backupCrops = Set<String>()
    override func setUpWithError() throws {
        continueAfterFailure = false
        executionTimeAllowance = 900
    }
    override func tearDownWithError() throws {
        if let app, app.state == .runningForeground { capture("backup-final"); app.terminate() }
    }
    private func capture(_ name: String) {
        // The focused backup experiment shares only the verified row crops.
        guard app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] != "backup-settings" else { return }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name; shot.lifetime = .keepAlways; add(shot)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"; tree.lifetime = .keepAlways; add(tree)
    }
    private func visible(_ element: XCUIElement) -> XCUIElement {
        for _ in 0..<12 {
            if element.exists && element.isHittable && element.frame.minY >= 145 && element.frame.maxY <= app.frame.maxY - 50 { return element }
            let above = element.exists && element.frame.minY < 145
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: above ? 0.35 : 0.77))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: above ? 0.77 : 0.35)))
        }
        XCTFail("Unreachable import/export control: \(element)"); return element
    }
    private func openLocalFilesStorage() {
        // DocumentManager loads out of process. Wait for its navigation before
        // querying locations or choosing the provider root as the destination.
        let started = ProcessInfo.processInfo.systemUptime
        let picker = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"]
        XCTAssertTrue(picker.waitForExistence(timeout: 25), "Native Files did not finish presenting")
        filesNavigationPhase(.surfaceReady, surface: .picker, started: started)
        navigateToLocalFilesStorage(in: app, navigation: picker, surface: .picker,
                                   locationTimeout: 10, titleTimeout: 20, started: started)
    }
    private func localStorageTitle(in navigation: XCUIElement) -> XCUIElement {
        navigation.descendants(matching: .any).matching(NSPredicate(format: "identifier != 'BackButton' AND (label == %@ OR label BEGINSWITH %@)",
            "On My iPhone", "On My iPhone,")).firstMatch
    }
    private func snapshot() throws -> [String: Any] {
        app.buttons["Read settings and export"].tap()
        let text = app.staticTexts["validation.backupSnapshot"].label
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }
    private func settings(_ snapshot: [String: Any]) throws -> [String: Any] {
        try XCTUnwrap(snapshot["settings"] as? [String: Any])
    }
    private func prepareFilesProvider(returningTo ready: XCUIElement? = nil) {
        // A successful simctl launch does not mean Files' provider has finished
        // its first-run indexing. Verify actual enumeration before opening an
        // export sheet; a blank system sheet is not a backup interaction result.
        let started = ProcessInfo.processInfo.systemUptime
        let files = XCUIApplication(bundleIdentifier: "com.apple.DocumentsApp")
        filesNavigationPhase(.activateRequested, surface: .files, started: started)
        files.activate()
        filesNavigationPhase(.activateReturned, surface: .files, started: started)
        let navigation = files.navigationBars.firstMatch
        let browse = files.tabBars["DOC.browsingModeTabBar"].buttons["Browse"]
        let title = localStorageTitle(in: navigation)
        let surfaceReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            title.exists || self.localFilesLocation(in: files, navigation: navigation)?.isHittable == true
                || browse.isHittable || self.localFilesBackButton(in: navigation).isHittable
                || self.browseFilesBackButton(in: navigation).isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [surfaceReady], timeout: 60), .completed,
                       "Simulator Files did not become ready")
        filesNavigationPhase(.surfaceReady, surface: .files, started: started)
        navigateToLocalFilesStorage(in: files, navigation: navigation, surface: .files,
                                   locationTimeout: 30, titleTimeout: 60, started: started)
        filesNavigationPhase(.appReturnRequested, surface: .files, started: started)
        app.activate()
        XCTAssertTrue((ready ?? app.buttons["Read settings and export"]).waitForExistence(timeout: 20))
        filesNavigationPhase(.appReady, surface: .files, started: started)
    }

    private enum FilesNavigationSurface: String { case files, picker, backup }
    private enum FilesNavigationPhase: String {
        case activateRequested = "activate_requested", activateReturned = "activate_returned"
        case surfaceReady = "surface_ready", browseRequested = "browse_requested", browseReturned = "browse_returned"
        case localBackRequested = "local_back_requested", localBackReturned = "local_back_returned"
        case browseBackRequested = "browse_back_requested", browseBackReturned = "browse_back_returned"
        case destinationReady = "destination_ready", locationRequested = "location_requested", locationReturned = "location_returned"
        case localRootReady = "local_root_ready", destinationUnavailable = "destination_unavailable"
        case appReturnRequested = "app_return_requested", appReady = "app_ready"
        case selectionStarted = "selection_started", fileReady = "file_ready", fileUnavailable = "file_unavailable"
        case thumbnailTapped = "thumbnail_tapped", rowTapped = "row_tapped", rowOffsetTapped = "row_offset_tapped"
        case openTapped = "open_tapped", selectionRetry = "selection_retry"
        case selectionResult = "selection_result", selectionStillOpen = "selection_still_open"
        case selectionDismissedWithoutResult = "selection_dismissed_without_result"
        case filenameChildTapped = "filename_child_tapped", filenameAreaTapped = "filename_area_tapped"
        case filenameDoubleTapped = "filename_double_tapped", filenameTapNoResult = "filename_tap_no_result"
        case filenameDoubleTapNoResult = "filename_double_tap_no_result", searchStemSubmitted = "search_stem_submitted"
        case searchExactTapped = "search_exact_tapped", searchTapNoResult = "search_tap_no_result"
        case keyboardOpenTapped = "keyboard_open_tapped"
        case malformedFixture = "malformed_fixture", settingsExport = "settings_export", exportReceipt = "export_receipt"
        case initialReview = "initial_review", pickerCancel = "picker_cancel", malformedReview = "malformed_review"
        case retryReview = "retry_review", selectiveReview = "selective_review", selectiveRelaunch = "selective_relaunch"
        case remainingReview = "remaining_review", restoredRelaunch = "restored_relaunch", verificationReview = "verification_review"
        case pasteReview = "paste_review", backupComplete = "backup_complete"
        case reviewControlPresent = "review_control_present", previewAvailable = "preview_available"
        case previewDisabled = "preview_disabled", backupAnalyzing = "backup_analyzing"
        case workspaceStale = "workspace_stale", importScreenPresent = "import_screen_present"
        case importChoiceDisabled = "import_choice_disabled", rejectionPresent = "rejection_present"
    }

    private func filesNavigationPhase(_ phase: FilesNavigationPhase, surface: FilesNavigationSurface, started: TimeInterval) {
        let elapsed = String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"),
                             max(0, ProcessInfo.processInfo.systemUptime - started))
        print("ELSEPIN_FILES_NAV surface=\(surface.rawValue) phase=\(phase.rawValue) elapsed_seconds=\(elapsed)")
    }

    private func localFilesLocation(in application: XCUIApplication, navigation: XCUIElement) -> XCUIElement? {
        let row = application.cells.containing(.staticText, identifier: "On My iPhone").firstMatch
        if row.exists { return row }
        let text = application.staticTexts["On My iPhone"].firstMatch
        // Some Files versions expose only location text. Do not confuse the
        // same text in a navigation title or Back control with a location row.
        guard text.exists, !navigation.exists || text.frame.minY >= navigation.frame.maxY else { return nil }
        return text
    }

    private func localFilesBackButton(in navigation: XCUIElement) -> XCUIElement {
        navigation.buttons.matching(NSPredicate(format: "identifier == 'BackButton' AND label == 'On My iPhone'")).firstMatch
    }

    private func browseFilesBackButton(in navigation: XCUIElement) -> XCUIElement {
        navigation.buttons.matching(NSPredicate(format: "identifier == 'BackButton' AND label == 'Browse'")).firstMatch
    }

    private func navigateToLocalFilesStorage(in application: XCUIApplication, navigation: XCUIElement,
                                            surface: FilesNavigationSurface, locationTimeout: TimeInterval,
                                            titleTimeout: TimeInterval, started: TimeInterval) {
        let title = localStorageTitle(in: navigation)
        let browse = application.tabBars["DOC.browsingModeTabBar"].buttons["Browse"]
        let deadline = ProcessInfo.processInfo.systemUptime + locationTimeout
        var selectedBrowse = false
        var selectedParent = false

        // Files may restore a provider root, a folder, or another tab. Resolve
        // the current state after each action; use Browse and a known parent at
        // most once each. All state waits share the original location timeout.
        for _ in 0..<3 {
            if title.exists { break }
            let localBack = localFilesBackButton(in: navigation)
            let browseBack = browseFilesBackButton(in: navigation)
            let destination = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                title.exists || self.localFilesLocation(in: application, navigation: navigation)?.isHittable == true
                    || (!selectedParent && (localBack.isHittable || browseBack.isHittable))
                    || (!selectedBrowse && browse.isHittable)
            }, object: nil)
            guard XCTWaiter.wait(for: [destination], timeout: max(0, deadline - ProcessInfo.processInfo.systemUptime)) == .completed else {
                filesNavigationPhase(.destinationUnavailable, surface: surface, started: started)
                XCTFail("Native Files did not expose its local provider or location row")
                return
            }
            if title.exists { break }
            if !selectedParent && localBack.isHittable {
                selectedParent = true
                filesNavigationPhase(.localBackRequested, surface: surface, started: started)
                localBack.tap()
                filesNavigationPhase(.localBackReturned, surface: surface, started: started)
            } else if let location = localFilesLocation(in: application, navigation: navigation), location.isHittable {
                filesNavigationPhase(.destinationReady, surface: surface, started: started)
                filesNavigationPhase(.locationRequested, surface: surface, started: started)
                location.tap()
                filesNavigationPhase(.locationReturned, surface: surface, started: started)
                break
            } else if !selectedParent && browseBack.isHittable {
                selectedParent = true
                filesNavigationPhase(.browseBackRequested, surface: surface, started: started)
                browseBack.tap()
                filesNavigationPhase(.browseBackReturned, surface: surface, started: started)
            } else if !selectedBrowse && browse.isHittable {
                selectedBrowse = true
                filesNavigationPhase(.browseRequested, surface: surface, started: started)
                browse.tap()
                filesNavigationPhase(.browseReturned, surface: surface, started: started)
            } else {
                filesNavigationPhase(.destinationUnavailable, surface: surface, started: started)
                XCTFail("Native Files navigation changed before its control could be selected")
                return
            }
        }
        // A Back button with the same label is not the provider's current title.
        // Keep this requirement even when Files was already at the local root.
        XCTAssertTrue(title.waitForExistence(timeout: titleTimeout), "Native Files did not open On My iPhone")
        filesNavigationPhase(.localRootReady, surface: surface, started: started)
    }
    private func openImport(named filename: String) {
        app.buttons["Import and export"].tap()
        app.buttons["Choose backup file"].tap()
        selectFile(named: filename, captureName: "33b-original-settings-file",
                   until: app.navigationBars["Review import"], inList: true)
    }
    private func selectFile(named filename: String, captureName: String, until result: XCUIElement, inList: Bool = false) {
        openLocalFilesStorage()
        _ = selectVisibleFile(named: filename, captureName: captureName, until: result, inList: inList)
    }

    private func selectVisibleFile(named filename: String, captureName: String, until result: XCUIElement,
                                   inList: Bool = false) -> TimeInterval {
        let picker = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"]
        let openButtons = [picker.buttons["Open"].firstMatch, app.navigationBars.buttons["Open"].firstMatch,
                           app.toolbars.buttons["Open"].firstMatch, app.keyboards.buttons["Open"].firstMatch,
                           app.buttons["Open"].firstMatch]
        let search = app.searchFields.firstMatch
        var searched = false
        var choseList = false
        func pickerPresented() -> Bool { picker.exists || (searched && search.exists) }
        let stem = (filename as NSString).deletingPathExtension
        let nameLabel = NSPredicate(format: "label == %@ OR label == %@", filename, stem)
        func cells(named name: String) -> XCUIElementQuery {
            app.cells.matching(NSPredicate(format: "identifier == %@ OR label == %@ OR label BEGINSWITH %@",
                name, name, "\(name),"))
        }
        let fullName = cells(named: filename)
        let hiddenExtension = cells(named: stem)
        func tappableFile() -> XCUIElement? {
            // Prefer the provider's exact file name if Files exposes it. Some
            // layouts only expose the display name with the extension hidden.
            let exact = fullName.firstMatch
            if exact.exists {
                return fullName.allElementsBoundByIndex.first { $0.isEnabled && $0.isHittable }
            }
            guard stem != filename else { return nil }
            return hiddenExtension.allElementsBoundByIndex.first { $0.isEnabled && $0.isHittable }
        }
        let started = ProcessInfo.processInfo.systemUptime
        func phase(_ phase: FilesNavigationPhase) { filesNavigationPhase(phase, surface: .picker, started: started) }
        phase(.selectionStarted)
        capture(captureName)
        let readinessDeadline = ProcessInfo.processInfo.systemUptime + 20
        func waitForReadiness(_ ready: @escaping () -> Bool) {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in ready() }, object: nil)
            _ = XCTWaiter.wait(for: [expectation], timeout: max(0, readinessDeadline - ProcessInfo.processInfo.systemUptime))
        }
        func isListRow(_ file: XCUIElement) -> Bool {
            let width = picker.frame.width
            // A Files list row spans the browser. Grid tiles occupy one column.
            return width > 0 && file.frame.width >= width * 0.75
        }
        if inList && tappableFile().map(isListRow) != true {
            let moreLabel = NSPredicate(format: "label MATCHES[c] %@ OR identifier == %@",
                "More( Options| Actions)?(…|[.]{3})?", "MoreButton")
            let moreButtons = [picker.buttons, app.navigationBars.buttons, app.toolbars.buttons]
                .map { $0.matching(moreLabel).firstMatch }
            func filesMore() -> XCUIElement? {
                moreButtons.first { $0.exists && $0.isHittable }
            }
            waitForReadiness { tappableFile().map(isListRow) == true || filesMore() != nil }
            if tappableFile().map(isListRow) != true {
                guard let more = filesMore() else {
                    phase(.fileUnavailable)
                    XCTFail("\(captureName): Files did not expose the More control for List view.")
                    return ProcessInfo.processInfo.systemUptime - started
                }
                more.tap()
                let listLabel = NSPredicate(format: "label MATCHES[c] %@", "(As )?List( View)?")
                let listControls = [app.buttons, app.menuItems].map { $0.matching(listLabel).firstMatch }
                func filesListOption() -> XCUIElement? {
                    listControls.first { $0.exists && $0.isHittable }
                }
                waitForReadiness { filesListOption() != nil }
                guard let list = filesListOption() else {
                    phase(.fileUnavailable)
                    XCTFail("\(captureName): Files did not expose the List option.")
                    return ProcessInfo.processInfo.systemUptime - started
                }
                list.tap()
                choseList = true
            }
        }
        func readyFile() -> XCUIElement? {
            guard let file = tappableFile(), !inList || isListRow(file) else { return nil }
            return file
        }
        waitForReadiness { readyFile() != nil }
        guard let file = readyFile() else {
            phase(.fileUnavailable)
            XCTFail("\(captureName): The expected Files item did not become tappable in the requested view.")
            return ProcessInfo.processInfo.systemUptime - started
        }
        phase(.fileReady)

        func nameControl(in row: XCUIElement) -> XCUIElement? {
            [row.buttons, row.links, row.staticTexts]
                .flatMap { $0.matching(nameLabel).allElementsBoundByIndex }
                .first { $0.isHittable && $0.isEnabled && row.frame.contains($0.frame) }
        }
        func captureSyntheticRow(_ label: String) {
            // Only this disposable export, verified against the picker row.
            guard inList, captureName == "33b-original-settings-file", picker.exists,
                  filename.range(of: #"^Elsepin-Settings(?: [0-9]+| \([0-9]+\))?\.json$"#,
                                 options: .regularExpression) != nil,
                  !backupCrops.contains(label),
                  let row = fullName.allElementsBoundByIndex.first(where: { $0.isHittable && $0.isEnabled }) else { return }
            let screen = app.frame
            let target = row.frame.insetBy(dx: 2, dy: 3)
            guard screen.contains(target), target.minY >= picker.frame.maxY,
                  target.width > 0, target.height > 0, target.height <= 96,
                  let pixels = XCUIScreen.main.screenshot().image.cgImage else { return }
            let scaleX = CGFloat(pixels.width) / screen.width
            let scaleY = CGFloat(pixels.height) / screen.height
            let region = CGRect(x: (target.minX - screen.minX) * scaleX,
                                y: (target.minY - screen.minY) * scaleY,
                                width: target.width * scaleX, height: target.height * scaleY).integral
            guard let rowPixels = pixels.cropping(to: region),
                  let png = UIImage(cgImage: rowPixels).pngData() else { return }
            let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
            attachment.name = label
            attachment.lifetime = .keepAlways
            add(attachment)
            backupCrops.insert(label)
        }

        func trace(_ stage: String, row: XCUIElement?) {
            guard inList else { return }
            func state(_ element: XCUIElement) -> String {
                guard element.exists else { return "missing" }
                if !element.isEnabled { return "disabled" }
                return element.isHittable ? "actionable" : "covered"
            }
            func bounds(_ frame: CGRect) -> [Int] {
                [frame.minX, frame.minY, frame.maxX, frame.maxY].map { value in
                    value.isFinite ? Int(max(-4096, min(4096, value.rounded()))) : 0
                }
            }
            let liveRow = row.flatMap { $0.exists ? $0 : nil }
            let browser = app.collectionViews.firstMatch
            let viewport = browser.exists ? browser.frame.intersection(app.frame) : app.frame
            let frame = liveRow?.frame ?? .zero
            let knownModes = ["Open", "Save", "Move", "Select", "Done"]
            let mode = knownModes.first { picker.staticTexts[$0].firstMatch.exists }?.lowercased() ?? "other"
            let controls = ["picker_open": state(openButtons[0]), "navigation_open": state(openButtons[1]),
                            "toolbar_open": state(openButtons[2]), "keyboard_open": state(openButtons[3]),
                            "root_open": state(openButtons[4]), "search": state(search),
                            "select": state(app.buttons["Select"].firstMatch), "edit": state(app.buttons["Edit"].firstMatch),
                            "done": state(app.buttons["Done"].firstMatch), "move": state(app.buttons["Move"].firstMatch),
                            "save": state(app.buttons["Save"].firstMatch), "cancel": state(app.buttons["Cancel"].firstMatch),
                            "quick_look": state(app.buttons["Quick Look"].firstMatch),
                            "preview": state(app.buttons["Preview"].firstMatch)]
            let payload: [String: Any] = [
                "stage": stage, "mode": mode, "controls": controls, "list_chosen": choseList, "search_submitted": searched,
                "rect": bounds(frame), "viewport": bounds(viewport), "navigation": bounds(picker.exists ? picker.frame : .zero),
                "role": liveRow.map { $0.elementType == .cell ? "cell" : "other" } ?? "missing",
                "center_visible": liveRow != nil && viewport.contains(CGPoint(x: frame.midX, y: frame.midY)),
                "exact_name_visible": fullName.firstMatch.exists, "row_enabled": liveRow?.isEnabled ?? false,
                "row_hittable": liveRow?.isHittable ?? false, "row_selected": liveRow?.isSelected ?? false,
                "picker_present": pickerPresented(), "review_visible": app.buttons["backup.review.apply"].exists,
                "extension_is_json": UTType(filenameExtension: (filename as NSString).pathExtension)?.conforms(to: .json) == true,
                "expected_result_visible": result.exists,
            ]
            if let data = try? JSONSerialization.data(withJSONObject: payload, options: .sortedKeys) {
                print("ELSEPIN_FILES_STATE \(String(decoding: data, as: UTF8.self))")
            }
        }
        func searchForFile() -> XCUIElement? {
            if !search.isHittable {
                let toggles = [picker.buttons, app.navigationBars.buttons, app.toolbars.buttons]
                    .map { $0["Search"].firstMatch }
                if let toggle = toggles.first(where: { $0.isHittable }) {
                    toggle.tap()
                } else {
                    let browser = app.collectionViews.firstMatch
                    if browser.isHittable { browser.swipeDown() }
                }
            }
            guard search.waitForExistence(timeout: 5), search.isHittable else { return nil }
            search.tap()
            let clear = search.buttons["Clear text"].firstMatch
            if clear.isHittable { clear.tap() }
            search.typeText(stem + "\n")
            searched = true
            phase(.searchStemSubmitted)
            func exactResult() -> XCUIElement? {
                // A result may expose the filename as a text, button, or
                // link rather than on its enclosing collection cell.
                let exact = NSPredicate(format: "label == %@ OR identifier == %@", filename, filename)
                let matches = [app.buttons, app.links, app.staticTexts]
                    .flatMap { $0.matching(exact).allElementsBoundByIndex }
                return matches.first { $0.isEnabled && $0.isHittable && $0.frame.minY >= picker.frame.maxY }
                    ?? fullName.allElementsBoundByIndex.first { $0.isEnabled && $0.isHittable }
            }
            let found = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                exactResult() != nil
            }, object: nil)
            _ = XCTWaiter.wait(for: [found], timeout: 10)
            return exactResult()
        }

        func actionableOpen() -> XCUIElement? {
            guard pickerPresented() else { return nil }
            return openButtons.first { $0.exists && $0.isEnabled && $0.isHittable }
        }
        func waitForSelection(timeout: TimeInterval = 25) -> Bool {
            let deadline = ProcessInfo.processInfo.systemUptime + timeout
            let next = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                result.exists || !pickerPresented() || actionableOpen() != nil
            }, object: nil)
            _ = XCTWaiter.wait(for: [next], timeout: timeout)
            if result.exists { return true }
            if !pickerPresented() {
                return result.waitForExistence(timeout: max(0, deadline - ProcessInfo.processInfo.systemUptime))
            }
            // Some Files presentations select a row before enabling Open.
            guard let open = actionableOpen() else { return false }
            open.tap()
            phase(open === openButtons[3] ? .keyboardOpenTapped : .openTapped)
            return result.waitForExistence(timeout: 25)
        }
        let thumbnail = file.images.firstMatch
        let tapThumbnail = !inList && thumbnail.exists && thumbnail.isHittable
        let firstTap = ProcessInfo.processInfo.systemUptime
        if inList {
            captureSyntheticRow("elsepin-files-row-before")
            if let title = nameControl(in: file) {
                title.tap()
                phase(.filenameChildTapped)
            } else {
                // Files can compress the whole row into one accessibility
                // element. Target the leading filename line within that row.
                file.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.32)).tap()
                phase(.filenameAreaTapped)
            }
        } else if tapThumbnail {
            thumbnail.tap()
            phase(.thumbnailTapped)
        } else {
            file.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
            phase(.rowOffsetTapped)
        }
        var opened = waitForSelection(timeout: inList ? 10 : 25) || result.exists
        if inList {
            captureSyntheticRow("elsepin-files-row-after")
            if !opened { phase(.filenameTapNoResult) }
        }
        if !opened { trace("after_tap", row: tappableFile() ?? file) }
        // Change the hit target on retry. The thumbnail or a row's default hit
        // point can appear tappable in the accessibility tree yet miss Files.
        if !opened && actionableOpen() != nil {
            phase(.selectionRetry)
            opened = waitForSelection()
        } else if !opened, pickerPresented() {
            phase(.selectionRetry)
            if inList {
                if let row = readyFile() {
                    if let title = nameControl(in: row) { title.doubleTap() }
                    else { row.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.32)).doubleTap() }
                    phase(.filenameDoubleTapped)
                    opened = waitForSelection(timeout: 8)
                    if !opened { phase(.filenameDoubleTapNoResult) }
                }
                if !opened && pickerPresented(), let match = searchForFile() {
                    trace("search_result", row: match)
                    (nameControl(in: match) ?? match).tap()
                    phase(.searchExactTapped)
                    opened = waitForSelection(timeout: 15)
                    if !opened { phase(.searchTapNoResult) }
                } else if !opened {
                    trace("search_unavailable", row: tappableFile())
                }
            } else if let retryFile = readyFile() {
                retryFile.tap()
                phase(.rowTapped)
                opened = waitForSelection()
            }
        }
        opened = opened || result.exists
        if !opened {
            trace("after_retry", row: tappableFile())
            let pickerStillOpen = pickerPresented()
            if !pickerStillOpen && app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] == "backup-settings" {
                let preview = app.buttons["Review selected backup"]
                let choice = app.buttons["Choose backup file"]
                if app.buttons["backup.review.apply"].exists { phase(.reviewControlPresent) }
                if preview.exists { phase(preview.isEnabled ? .previewAvailable : .previewDisabled) }
                if choice.exists {
                    phase(.importScreenPresent)
                    if !choice.isEnabled { phase(.importChoiceDisabled) }
                }
                if app.staticTexts["Analyzing backup…"].firstMatch.exists { phase(.backupAnalyzing) }
                if app.staticTexts["The data workspace changed. Reopen this screen."].firstMatch.exists {
                    phase(.workspaceStale)
                }
                if app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@",
                    "This isn't a complete Elsepin backup.")).firstMatch.exists { phase(.rejectionPresent) }
            }
            phase(pickerStillOpen ? .selectionStillOpen : .selectionDismissedWithoutResult)
            let message = pickerStillOpen
                ? "Files stayed open after selecting the expected item."
                : "Files closed without showing the expected import result."
            XCTFail("\(captureName): \(message)")
        } else {
            phase(.selectionResult)
        }
        return ProcessInfo.processInfo.systemUptime - firstTap
    }
    private func saveToLocalFiles() {
        let export = app.navigationBars.buttons["Export"].firstMatch
        if export.exists { export.tap() }
        else { app.navigationBars.buttons["Save"].tap() }
        let replace = app.buttons["Replace"].firstMatch
        if replace.waitForExistence(timeout: 2) { replace.tap() }
    }

    @discardableResult
    private func exportValidationFixture(named filename: String, allowProviderExtension: Bool = false) -> String {
        let item = app.buttons["validation.exportFixture.\(filename)"]
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Missing export fixture \(filename)")
        item.tap()
        openLocalFilesStorage()
        saveToLocalFiles()
        let status = app.staticTexts["validation.fixtureExportStatus"]
        if !status.waitForExistence(timeout: 20) { capture("fixture-export-\(filename)-failure") }
        XCTAssertTrue(status.exists, "Files did not confirm \(filename)")
        let label = status.label
        XCTAssertTrue(label.hasPrefix("Staged "), label)
        let exportedFilename = String(label.dropFirst("Staged ".count))
        if allowProviderExtension && (exportedFilename as NSString).deletingPathExtension == filename {
            return exportedFilename
        }
        XCTAssertEqual(exportedFilename, filename)
        return exportedFilename
    }
    private func expandSettings() {
        let group = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Settings ·'")).firstMatch
        visible(group).tap()
    }
    private func applyImport() {
        visible(app.buttons["backup.review.apply"]).tap()
        let confirm = importConfirmation
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Import complete.'")).firstMatch.waitForExistence(timeout: 10))
        app.buttons["Close backup test"].tap()
    }

    private var importConfirmation: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@",
            "Import selected changes", "backup.review.apply")).firstMatch
    }

    func testGPXExportAndImportThroughNativeFiles() throws {
        let exportedName = "Harbor switchback"
        launchNativeGPX("home-solid-gpx-round-trip")
        openGPXLibraryRoute(named: exportedName, subtitle: "Harbor entrance → Harbor overlook")

        XCTAssertTrue(visible(app.buttons["Save changes"]).isHittable)
        visible(app.buttons["Options"]).tap()
        visible(app.buttons["Export route"]).tap()
        openLocalFilesStorage()
        saveToLocalFiles()
        XCTAssertTrue(app.navigationBars["FullDocumentManagerViewControllerNavigationBar"].waitForNonExistence(timeout: 10))

        visible(app.buttons["Import GPX"]).tap()
        let review = app.navigationBars["Import GPX"]
        selectFile(named: "Elsepin-Route.gpx", captureName: "native-gpx-files", until: review)
        XCTAssertTrue(app.staticTexts["3 points"].waitForExistence(timeout: 10))
        let path = app.descendants(matching: .any)["gpx.path"].firstMatch
        XCTAssertTrue((path.exists && (path.label.contains(exportedName) || (path.value as? String)?.contains(exportedName) == true))
            || app.staticTexts[exportedName].exists || app.buttons[exportedName].exists,
            "The GPX review should show the exported track name")
        let apply = app.buttons["gpx.apply"]
        XCTAssertTrue(apply.isEnabled)
        capture("native-gpx-review")
        apply.tap()
        XCTAssertTrue(review.waitForNonExistence(timeout: 10))
        XCTAssertTrue(gpxPlanner.exists)
        // Applying a GPX creates a new draft on the planner, separate from the
        // saved Library entry used to export these coordinates.
        let saveNew = app.buttons["Save route"]
        for _ in 0..<5 where !saveNew.exists { app.swipeDown() }
        XCTAssertTrue(saveNew.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Save changes"].exists)
        visible(saveNew).tap()
        let save = app.alerts["Save trip"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        capture("native-gpx-round-trip-default-name")
        XCTAssertEqual(save.textFields.firstMatch.value as? String, exportedName,
                       "Use this path discarded the exported track name before saving")
        save.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Trip saved with its place names and stops."].waitForExistence(timeout: 10))
        closeGPXPlanner()
        openGPXLibraryRoute(named: exportedName, subtitle: "Path start → Path end")
        visible(app.buttons["Save changes"]).tap()
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertEqual(save.textFields.firstMatch.value as? String, exportedName)
        save.buttons["Cancel"].tap()
        closeGPXPlanner()
        app.buttons["validation.readGPXDiskReport"].tap()
        let text = app.staticTexts["validation.gpxDiskReport"].label
        let report = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        XCTAssertEqual(report["originalCount"] as? Int, 1)
        XCTAssertEqual(report["importCount"] as? Int, 1)
        XCTAssertEqual(report["originalID"] as? String, "5E1E4E2B-DC57-4571-BA48-947E26A5E111")
        XCTAssertEqual(report["newCopyHasDistinctID"] as? Bool, true)
        XCTAssertEqual(report["originalHasExactGeometry"] as? Bool, true)
        XCTAssertEqual(report["importHasExactEndpoints"] as? Bool, true)
        XCTAssertEqual(report["importHasExactTurn"] as? Bool, true)
        capture("native-gpx-round-trip-reopened-geometry")
    }

    private var gpxPlanner: XCUIElement { app.navigationBars["Plan a route"] }

    private func launchNativeGPX(_ scenario: String) {
        app = XCUIApplication()
        app.launchArguments = ["--elsepin-ui-test"]
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = scenario
        app.launch()
        let libraryTab = app.tabBars.buttons["Library"]
        XCTAssertTrue(libraryTab.waitForExistence(timeout: 20))
        prepareFilesProvider(returningTo: libraryTab)
    }

    private func openGPXLibraryRoute(named name: String, subtitle: String? = nil) {
        app.tabBars.buttons["Library"].tap()
        let routes = app.buttons["Routes"]
        XCTAssertTrue(routes.waitForExistence(timeout: 10))
        routes.tap()
        let rowLabel = subtitle.map { NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", name, $0) }
            ?? NSPredicate(format: "label BEGINSWITH %@", name)
        let row = app.buttons.matching(rowLabel).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Missing Library route \(name)")
        row.tap()
        XCTAssertTrue(gpxPlanner.waitForExistence(timeout: 10))
    }

    private func openGPXImportPicker() {
        let options = visible(app.buttons["Options"])
        if options.value as? String != "Expanded" { options.tap() }
        visible(app.buttons["Import GPX"]).tap()
        openLocalFilesStorage()
    }

    private func closeGPXPlanner() {
        gpxPlanner.buttons["Cancel"].tap()
        XCTAssertTrue(gpxPlanner.waitForNonExistence(timeout: 10))
    }

    private func verifyReopenedGPXName(_ name: String) {
        openGPXLibraryRoute(named: name)
        visible(app.buttons["Save changes"]).tap()
        let save = app.alerts["Save trip"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertEqual(save.textFields.firstMatch.value as? String, name)
        save.buttons["Cancel"].tap()
        closeGPXPlanner()
    }

    private func gpxDiskMeasurement(for filename: String) throws -> [String: Any] {
        app.buttons["validation.readGPXDiskReport"].tap()
        let text = app.staticTexts["validation.gpxDiskReport"].label
        let report = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [[String: Any]])
        return try XCTUnwrap(report.first { $0["filename"] as? String == filename })
    }

    private func evidenceAttachment(_ measurement: [String: Any], named name: String) throws -> XCTAttachment {
        let data = try JSONSerialization.data(withJSONObject: measurement, options: [.prettyPrinted, .sortedKeys])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = name
        attachment.lifetime = .keepAlways
        return attachment
    }

    func testMalformedGPXThroughNativeFilesRetriesWithoutReplacingRoute() {
        launchNativeGPX("home-solid-gpx-malformed")
        exportValidationFixture(named: "QA-GPX-malformed.gpx")
        exportValidationFixture(named: "QA-GPX-small.gpx")
        openGPXLibraryRoute(named: "Test botanical garden walking route")
        openGPXImportPicker()
        let error = app.staticTexts["gpx.error"]
        _ = selectVisibleFile(named: "QA-GPX-malformed.gpx", captureName: "native-gpx-malformed-files", until: error)
        let message = error.label
        XCTAssertTrue(message.contains("GPX"))
        XCTAssertFalse(app.buttons["gpx.apply"].exists)
        let retry = app.buttons["gpx.retry"]
        XCTAssertTrue(retry.isHittable)
        retry.tap()
        XCTAssertTrue(error.waitForExistence(timeout: 15))
        XCTAssertEqual(error.label, message)
        XCTAssertFalse(app.buttons["gpx.apply"].exists)
        capture("native-gpx-malformed-retry")
        let chooseAnother = app.buttons["gpx.chooseAnother"]
        XCTAssertTrue(chooseAnother.isHittable)
        chooseAnother.tap()
        XCTAssertTrue(error.waitForNonExistence(timeout: 10))
        let picker = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"]
        XCTAssertTrue(picker.waitForExistence(timeout: 25), "Choose another file should reopen native Files")
        picker.buttons["Cancel"].tap()
        XCTAssertTrue(picker.waitForNonExistence(timeout: 10))
        visible(app.buttons["Save changes"]).tap()
        let save = app.alerts["Save trip"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertEqual(save.textFields.firstMatch.value as? String,
                       "Test botanical garden walking route beside the riverside observatory and community orchard")
        save.buttons["Cancel"].tap()

        openGPXImportPicker()
        let apply = app.buttons["gpx.apply"]
        _ = selectVisibleFile(named: "QA-GPX-small.gpx", captureName: "native-gpx-valid-after-malformed", until: apply)
        XCTAssertTrue(app.staticTexts["64 points"].exists)
        XCTAssertTrue(apply.isEnabled)
        apply.tap()
        XCTAssertTrue(app.navigationBars["Import GPX"].waitForNonExistence(timeout: 15))
        let saveRoute = app.buttons["Save route"]
        for _ in 0..<5 where !saveRoute.exists { app.swipeDown() }
        visible(saveRoute).tap()
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        save.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Save changes"].waitForExistence(timeout: 30))
        closeGPXPlanner()
        openGPXLibraryRoute(named: "Test botanical garden walking route")
        XCTAssertTrue(visible(app.buttons["Save changes"]).isEnabled)
        closeGPXPlanner()
        openGPXLibraryRoute(named: "QA small source", subtitle: "Path start → Path end")
        visible(app.buttons["Save changes"]).tap()
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertEqual(save.textFields.firstMatch.value as? String, "QA small source")
        capture("native-gpx-valid-after-malformed-saved")
    }

    func testExtensionlessGPXThroughNativeFilesSavesAndReopens() throws {
        let sourceFilename = "QA-GPX-extensionless"
        let routeName = "QA generic data source"
        launchNativeGPX("home-solid-gpx-generic-data")
        let selectedFilename = exportValidationFixture(named: sourceFilename, allowProviderExtension: true)
        openGPXLibraryRoute(named: "Test botanical garden walking route")
        openGPXImportPicker()
        let apply = app.buttons["gpx.apply"]
        _ = selectVisibleFile(named: selectedFilename, captureName: "native-gpx-extensionless-files", until: apply)
        XCTAssertTrue(app.staticTexts["64 points"].exists)
        XCTAssertTrue(apply.isEnabled)
        apply.tap()
        XCTAssertTrue(app.navigationBars["Import GPX"].waitForNonExistence(timeout: 15))
        let saveRoute = app.buttons["Save route"]
        for _ in 0..<5 where !saveRoute.exists { app.swipeDown() }
        visible(saveRoute).tap()
        let save = app.alerts["Save trip"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertEqual(save.textFields.firstMatch.value as? String, routeName)
        save.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Save changes"].waitForExistence(timeout: 30))
        closeGPXPlanner()
        verifyReopenedGPXName(routeName)

        var measurement = try gpxDiskMeasurement(for: sourceFilename)
        let provider = measurement["providerExport"] as? [String: Any]
        measurement["requestedExportType"] = "public.data"
        measurement["selectedFilename"] = selectedFilename
        if provider?["contentType"] == nil || provider?["bytes"] == nil {
            measurement["providerObservationLimit"] = "The native export destination did not expose all resource metadata."
        }
        add(try evidenceAttachment(measurement, named: "native-gpx-extensionless-type-and-bytes"))
        XCTAssertEqual(measurement["name"] as? String, routeName)
        XCTAssertEqual(measurement["fromGPX"] as? Bool, true)
        XCTAssertEqual(measurement["matches"] as? Int, 1)
        XCTAssertEqual(measurement["verticesRetainedInOrder"] as? Int, 5)
        XCTAssertEqual(measurement["endpointsRetained"] as? Bool, true)
        if let observedFile = provider?["filename"] as? String { XCTAssertEqual(observedFile, selectedFilename) }
        if let size = provider?["bytes"] as? Int { XCTAssertEqual(size, measurement["sourceBytes"] as? Int) }
        if let identical = provider?["matchesSourceBytes"] as? Bool { XCTAssertTrue(identical) }
    }

    func testNativeGPXImportSizesSaveAndReopen() throws {
        let samples = [
            (filename: "QA-GPX-small.gpx", name: "QA small", points: 64),
            (filename: "QA-GPX-medium.bin", name: "QA medium", points: 4_096),
            (filename: "QA-GPX-large.gpx", name: "QA large", points: 90_000)
        ]
        launchNativeGPX("home-solid-gpx-sizes")
        var previousBytes = 0
        for (index, sample) in samples.enumerated() {
            try XCTContext.runActivity(named: "Import, save and reopen \(sample.filename)") { activity in
                exportValidationFixture(named: sample.filename)
                openGPXLibraryRoute(named: "Test botanical garden walking route")
                openGPXImportPicker()
                let apply = app.buttons["gpx.apply"]
                let reviewTime = selectVisibleFile(named: sample.filename,
                    captureName: "\(sample.filename)-files", until: apply)
                XCTAssertTrue(app.staticTexts["\(sample.points.formatted()) points"].exists)
                XCTAssertTrue(apply.isEnabled)
                capture("\(sample.filename)-review")
                apply.tap()
                XCTAssertTrue(app.navigationBars["Import GPX"].waitForNonExistence(timeout: 15))
                XCTAssertTrue(gpxPlanner.exists)
                let saveRoute = app.buttons["Save route"]
                for _ in 0..<5 where !saveRoute.exists { app.swipeDown() }
                visible(saveRoute).tap()
                let save = app.alerts["Save trip"]
                XCTAssertTrue(save.waitForExistence(timeout: 10))
                let field = save.textFields.firstMatch
                let previous = try XCTUnwrap(field.value as? String)
                field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
                field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: previous.count) + sample.name)
                XCTAssertEqual(field.value as? String, sample.name)
                let startedAt = ProcessInfo.processInfo.systemUptime
                save.buttons["Save"].tap()
                XCTAssertTrue(app.buttons["Save changes"].waitForExistence(timeout: 30))
                let saveTime = ProcessInfo.processInfo.systemUptime - startedAt
                closeGPXPlanner()

                let relaunched = index == samples.count - 1
                if relaunched {
                    app.terminate()
                    app.launchArguments.append("--preserve-gpx-test-data")
                    app.launch()
                    XCTAssertTrue(app.tabBars.buttons["Library"].waitForExistence(timeout: 20))
                }
                verifyReopenedGPXName(sample.name)
                var measurement = try gpxDiskMeasurement(for: sample.filename)
                XCTAssertEqual(measurement["name"] as? String, sample.name)
                XCTAssertEqual(measurement["sourcePoints"] as? Int, sample.points)
                XCTAssertGreaterThanOrEqual(measurement["persistedPoints"] as? Int ?? 0, sample.points)
                XCTAssertEqual(measurement["matches"] as? Int, 1)
                XCTAssertEqual(measurement["fromGPX"] as? Bool, true)
                XCTAssertEqual(measurement["verticesRetainedInOrder"] as? Int, 5)
                XCTAssertEqual(measurement["endpointsRetained"] as? Bool, true)
                let bytes = try XCTUnwrap(measurement["sourceBytes"] as? Int)
                XCTAssertGreaterThan(bytes, previousBytes)
                if let providerExport = measurement["providerExport"] as? [String: Any] {
                    if let providerBytes = providerExport["bytes"] as? Int { XCTAssertEqual(providerBytes, bytes) }
                    if let identical = providerExport["matchesSourceBytes"] as? Bool { XCTAssertTrue(identical) }
                }
                previousBytes = bytes
                measurement["reopenedAfterAppRelaunch"] = relaunched
                measurement["uiTimings"] = ["filesSelectionToReviewSeconds": reviewTime, "saveConfirmationToSavedSeconds": saveTime]
                activity.add(try evidenceAttachment(measurement, named: "\(sample.filename)-measurement"))
                if relaunched {
                    XCTAssertEqual(measurement["legacyHistoryBytes"] as? Int, 0)
                    XCTAssertEqual(measurement["historyHasLargeRoute"] as? Bool, true)
                }
            }
        }
    }

    func testSolidTabsLeaveSettingsAndPastedBackupReviewReachable() {
        app = XCUIApplication()
        app.launchArguments = ["--elsepin-ui-test"]
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = "home-solid-backup"
        app.launch()
        let settingsTab = app.tabBars.buttons["Settings"]
        XCTAssertTrue(settingsTab.waitForExistence(timeout: 20))
        settingsTab.tap()

        func bottomControl(_ label: String) -> XCUIElement {
            let button = app.buttons[label]
            for _ in 0..<8 {
                if button.exists && button.isHittable && button.frame.maxY <= settingsTab.frame.minY { return button }
                app.swipeUp()
            }
            XCTFail("\(label) must scroll fully above solid navigation")
            return button
        }

        bottomControl("About Elsepin").tap()
        XCTAssertTrue(app.navigationBars["About Elsepin"].waitForExistence(timeout: 10))
        _ = bottomControl("Licenses & acknowledgments")
        app.navigationBars.buttons.firstMatch.tap()

        bottomControl("Advanced & experimental").tap()
        XCTAssertTrue(app.navigationBars["Advanced & experimental"].waitForExistence(timeout: 10))
        _ = bottomControl("Wipe everything…")
        app.navigationBars.buttons.firstMatch.tap()

        app.swipeDown()
        visible(app.buttons["Import & export"]).tap()
        let paste = app.buttons["backup.paste"]
        XCTAssertTrue(paste.waitForExistence(timeout: 10))
        XCTAssertTrue(paste.isEnabled)
        paste.tap()
        let review = app.navigationBars["Review import"]
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["backup.review.summary"].label, "1 pin")
        _ = bottomControl("Cancel import")
        bottomControl("backup.review.apply").tap()
        XCTAssertTrue(importConfirmation.waitForExistence(timeout: 5))
        capture("backup-confirmation-above-solid-tabs")
        importConfirmation.tap()
        XCTAssertTrue(app.staticTexts["Import complete. 1 pin."].waitForExistence(timeout: 10))
        XCTAssertTrue(app.navigationBars["Import & export"].exists)

        paste.tap()
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["backup.review.summary"].label, "No changes selected")
        XCTAssertFalse(app.buttons["backup.review.apply"].isEnabled)
        bottomControl("Cancel import").tap()
        XCTAssertTrue(app.navigationBars["Import & export"].exists)

        app.tabBars.buttons["Library"].tap()
        XCTAssertTrue(app.buttons["Options for New backup pin"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Options for Test botanical garden walking route beside the riverside observatory and community orchard"].exists)
        XCTAssertFalse(app.buttons["Options for Incoming duplicate pin"].exists)
    }

    func testUnreadableTripsBlockBothTripExportsButAllowSettings() throws {
        app = XCUIApplication()
        app.launchArguments = ["--elsepin-ui-test"]
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = "backup-unreadable-trips"
        app.launch()
        XCTAssertTrue(app.buttons["Read settings and export"].waitForExistence(timeout: 20))
        let error = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Export stopped. Saved trips couldn’t be read.")).firstMatch
        let contents = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Backup contents'")).firstMatch
        let nativePicker = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"]
        app.buttons["Import and export"].tap()

        func assertExportBlocked(_ confirmation: String) {
            visible(app.buttons["Export backup"]).tap()
            app.buttons[confirmation].tap()
            XCTAssertTrue(error.waitForExistence(timeout: 10))
            XCTAssertFalse(nativePicker.waitForExistence(timeout: 2))
        }
        assertExportBlocked("Export everything")
        visible(contents).tap()
        app.buttons["Saved pins, routes & areas"].tap()
        assertExportBlocked("Export saved pins, routes & areas")
        capture("unreadable-trips-export-blocked")

        app.buttons["Close backup test"].tap()
        let after = try snapshot()
        XCTAssertEqual(after["originalKept"] as? Bool, true)
        XCTAssertNil(after["readableTripCount"])

        prepareFilesProvider()
        app.buttons["Import and export"].tap()
        visible(contents).tap()
        app.buttons["Settings"].tap()
        visible(app.buttons["Export backup"]).tap()
        app.buttons["Export settings"].tap()
        XCTAssertTrue(nativePicker.waitForExistence(timeout: 25))
        capture("unreadable-trips-settings-export-available")
    }

    func testCorruptionAfterLibraryOpenedBlocksTripExport() throws {
        app = XCUIApplication()
        app.launchArguments = ["--elsepin-ui-test"]
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = "backup-late-trip-corruption"
        app.launch()
        let corrupt = app.buttons["Corrupt trips after opening library"]
        XCTAssertTrue(corrupt.waitForExistence(timeout: 20))
        corrupt.tap()
        XCTAssertEqual(try snapshot()["originalKept"] as? Bool, true)

        app.buttons["Import and export"].tap()
        visible(app.buttons["Export backup"]).tap()
        app.buttons["Export everything"].tap()
        let error = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Export stopped. Saved trips couldn’t be read.")).firstMatch
        XCTAssertTrue(error.waitForExistence(timeout: 10))
        XCTAssertFalse(app.navigationBars["FullDocumentManagerViewControllerNavigationBar"].exists)
        app.buttons["Close backup test"].tap()
        XCTAssertEqual(try snapshot()["originalKept"] as? Bool, true)
    }

    func testSettingsExportFileSelectiveImportAndRelaunch() throws {
        let started = ProcessInfo.processInfo.systemUptime
        func phase(_ phase: FilesNavigationPhase) { filesNavigationPhase(phase, surface: .backup, started: started) }
        app = XCUIApplication()
        app.launchArguments = ["--elsepin-ui-test"]
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = "backup-settings"
        app.launch()
        XCTAssertTrue(app.buttons["Read settings and export"].waitForExistence(timeout: 20))
        prepareFilesProvider()
        phase(.malformedFixture)
        let malformedFilename = "Malformed-Validation-Backup.json"
        exportValidationFixture(named: malformedFilename)
        let baseline = try snapshot()
        XCTAssertEqual(baseline["readableTripCount"] as? Int, 1)
        XCTAssertEqual(baseline["pinCount"] as? Int, 1)
        let original = try settings(baseline)
        phase(.settingsExport)
        app.buttons["Import and export"].tap()
        visible(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Backup contents'")).firstMatch).tap()
        app.buttons["Settings"].tap()
        app.buttons["Export backup"].tap()
        app.buttons["Export settings"].tap()
        capture("32-native-settings-export-picker")
        openLocalFilesStorage()
        capture("33-local-export-destination")
        saveToLocalFiles()
        XCTAssertTrue(app.staticTexts["Backup exported."].waitForExistence(timeout: 10))
        phase(.exportReceipt)
        app.buttons["Close backup test"].tap()
        var exported = try snapshot()
        for _ in 0..<20 where exported["export"] == nil {
            Thread.sleep(forTimeInterval: 0.5)
            exported = try snapshot()
        }
        XCTAssertEqual(exported["valid"] as? Bool, true)
        let backup = try XCTUnwrap(exported["export"] as? [String: Any])
        XCTAssertEqual(backup["categories"] as? [String], ["settings"])
        XCTAssertEqual((backup["trips"] as? [Any])?.count, 0)
        XCTAssertEqual((backup["places"] as? [Any])?.count, 0)
        let exportedSettings = try XCTUnwrap(backup["preferences"] as? [String: Any])
        XCTAssertTrue(NSDictionary(dictionary: original).isEqual(to: exportedSettings))
        let filename = try XCTUnwrap(exported["file"] as? String)

        app.buttons["Change disposable settings"].tap()
        let changed = try settings(snapshot())
        XCTAssertFalse(NSDictionary(dictionary: original).isEqual(to: changed))
        phase(.initialReview)
        openImport(named: filename)
        XCTAssertEqual(app.staticTexts["backup.review.summary"].label, "No changes selected")
        XCTAssertTrue(app.buttons["Settings · Keep current"].exists)
        XCTAssertFalse(visible(app.buttons["backup.review.apply"]).isEnabled, "Settings must start unchecked")
        capture("34-import-starts-unchecked")
        // Back retains the valid preview. Canceling Files while choosing a
        // replacement must keep that preview available and release the picker.
        let review = app.navigationBars["Review import"]
        phase(.pickerCancel)
        review.buttons["BackButton"].tap()
        let chooseFile = app.buttons["Choose backup file"]
        XCTAssertTrue(chooseFile.waitForExistence(timeout: 5))
        chooseFile.tap()
        let cancelFiles = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"].buttons["Cancel"]
        XCTAssertTrue(cancelFiles.waitForExistence(timeout: 25))
        cancelFiles.tap()
        XCTAssertTrue(app.staticTexts["No file selected. Your previous preview is unchanged."].waitForExistence(timeout: 10))
        XCTAssertTrue(chooseFile.isEnabled)
        app.buttons["Review selected backup"].tap()
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        XCTAssertFalse(visible(app.buttons["backup.review.apply"]).isEnabled)

        // Replace through the real picker with truncated JSON. The rejection
        // must leave the previous preview available and let Files open again.
        phase(.malformedReview)
        review.buttons["BackButton"].tap()
        XCTAssertTrue(chooseFile.waitForExistence(timeout: 5))
        chooseFile.tap()
        let invalidBackup = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@",
            "This isn't a complete Elsepin backup.")).firstMatch
        selectFile(named: malformedFilename, captureName: "34a-malformed-json-in-files", until: invalidBackup, inList: true)
        XCTAssertFalse(review.exists)
        XCTAssertTrue(chooseFile.isEnabled)
        capture("34b-malformed-json-rejected")
        app.buttons["Review selected backup"].tap()
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        XCTAssertFalse(visible(app.buttons["backup.review.apply"]).isEnabled)
        review.buttons["BackButton"].tap()
        XCTAssertTrue(chooseFile.waitForExistence(timeout: 5))
        phase(.retryReview)
        chooseFile.tap()
        selectFile(named: filename, captureName: "34c-valid-json-retry-in-files", until: review, inList: true)
        XCTAssertFalse(visible(app.buttons["backup.review.apply"]).isEnabled)
        visible(app.buttons["Cancel import"]).tap()
        app.buttons["Close backup test"].tap()
        let afterCancel = try snapshot()
        XCTAssertTrue(NSDictionary(dictionary: try settings(afterCancel)).isEqual(to: changed),
            "Canceling the picker or review, or rejecting malformed JSON, changed settings")
        XCTAssertEqual(afterCancel["tripCount"] as? Int, baseline["tripCount"] as? Int)
        XCTAssertEqual(afterCancel["pinCount"] as? Int, baseline["pinCount"] as? Int)

        phase(.selectiveReview)
        openImport(named: filename)
        expandSettings()
        visible(app.buttons["Select all settings"]).tap()
        let drive = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Drive preset'")).firstMatch
        visible(drive).tap()
        XCTAssertEqual(drive.value as? String, "Not selected")
        capture("35-import-leaves-drive-unchecked")
        applyImport()
        let beforeRelaunch = try snapshot()
        add(try evidenceAttachment(beforeRelaunch, named: "selective-backup-before-relaunch"))
        let partial = try settings(beforeRelaunch)
        var expectedPartial = original
        var speeds = try XCTUnwrap(original["usualSpeeds"] as? [String: Any])
        speeds["drive"] = 1
        expectedPartial["usualSpeeds"] = speeds
        XCTAssertTrue(NSDictionary(dictionary: partial).isEqual(to: expectedPartial), "Selective import changed an unchecked value or missed a selected value")

        phase(.selectiveRelaunch)
        app.terminate()
        app.launchArguments.append("--preserve-backup-test-data")
        app.launch()
        XCTAssertTrue(app.buttons["Read settings and export"].waitForExistence(timeout: 20))
        let partialAfterRelaunch = try snapshot()
        add(try evidenceAttachment(partialAfterRelaunch, named: "selective-backup-after-relaunch"))
        XCTAssertTrue(NSDictionary(dictionary: try settings(partialAfterRelaunch)).isEqual(to: expectedPartial),
            "Selected settings or the unchecked Drive preset did not persist through relaunch")
        XCTAssertEqual(partialAfterRelaunch["tripCount"] as? Int, baseline["tripCount"] as? Int)
        XCTAssertEqual(partialAfterRelaunch["pinCount"] as? Int, baseline["pinCount"] as? Int)
        capture("35a-selective-settings-after-relaunch")

        phase(.remainingReview)
        openImport(named: filename)
        expandSettings()
        XCTAssertEqual(visible(drive).value as? String, "Not selected")
        visible(app.buttons["Select all settings"]).tap()
        XCTAssertEqual(visible(drive).value as? String, "Selected for import")
        XCTAssertTrue(visible(app.buttons["Settings · 1 selected"]).exists)
        app.swipeDown()
        XCTAssertEqual(app.staticTexts["backup.review.summary"].label, "1 setting")
        applyImport()
        XCTAssertTrue(NSDictionary(dictionary: try settings(snapshot())).isEqual(to: original))
        phase(.restoredRelaunch)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Read settings and export"].waitForExistence(timeout: 20))
        let reopened = try snapshot()
        XCTAssertTrue(NSDictionary(dictionary: try settings(reopened)).isEqual(to: original), "Restored settings did not persist through relaunch")
        XCTAssertEqual(reopened["tripCount"] as? Int, baseline["tripCount"] as? Int)
        XCTAssertEqual(reopened["pinCount"] as? Int, baseline["pinCount"] as? Int)
        phase(.verificationReview)
        openImport(named: filename)
        XCTAssertFalse(visible(app.buttons["backup.review.apply"]).isEnabled, "Reimport should have no settings left to change")
        expandSettings()
        let selectAll = app.buttons["Select all settings"]
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        XCTAssertFalse(selectAll.isEnabled, "All settings should match the restored backup")
        capture("36-reimport-after-relaunch-no-changes")
        visible(app.buttons["Cancel import"]).tap()
        app.buttons["Close backup test"].tap()

        // Keep the existing paste alternative working, using bytes from the
        // real export above rather than constructing an artificial backup.
        phase(.pasteReview)
        app.buttons["Change disposable settings"].tap()
        app.buttons["Copy exported backup text"].tap()
        app.buttons["Import and export"].tap()
        let paste = app.buttons["backup.paste"]
        XCTAssertTrue(paste.waitForExistence(timeout: 5))
        XCTAssertTrue(paste.isEnabled)
        paste.tap()
        XCTAssertTrue(app.navigationBars["Review import"].waitForExistence(timeout: 10))
        expandSettings()
        visible(app.buttons["Select all settings"]).tap()
        capture("37-paste-import-retained")
        applyImport()
        XCTAssertTrue(NSDictionary(dictionary: try settings(snapshot())).isEqual(to: original))
        phase(.backupComplete)
    }
}
