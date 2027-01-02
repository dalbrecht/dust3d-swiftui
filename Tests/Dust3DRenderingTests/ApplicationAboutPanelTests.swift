import AppKit
import XCTest

@testable import Dust3DRendering

@MainActor
final class ApplicationAboutPanelTests: XCTestCase {
    func testPackagedAboutUsesEmbeddedResourcesWithoutDevelopmentLookup() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let app = try resourceFixture(at: root.appendingPathComponent("Copied.app"), identifier: "test.app")
        let resources = try XCTUnwrap(app.resourceURL)
        let embedded = try resourceFixture(
            at: resources.appendingPathComponent("Dust3DNative_Dust3DRendering.bundle"), identifier: "test.resources")
        let license = "Copyright Embedded Owner\nEmbedded license only"
        try license.write(
            to: try XCTUnwrap(embedded.resourceURL).appendingPathComponent("ApplicationLicense.txt"), atomically: true,
            encoding: .utf8)
        try "Embedded authors".write(
            to: try XCTUnwrap(embedded.resourceURL).appendingPathComponent("ApplicationAuthors.txt"), atomically: true,
            encoding: .utf8)
        try "Embedded contributors".write(
            to: try XCTUnwrap(embedded.resourceURL).appendingPathComponent("ApplicationContributors.txt"),
            atomically: true, encoding: .utf8)
        try "Embedded supporters".write(
            to: try XCTUnwrap(embedded.resourceURL).appendingPathComponent("ApplicationSupporters.txt"),
            atomically: true, encoding: .utf8)
        try "Embedded notices".write(
            to: try XCTUnwrap(embedded.resourceURL).appendingPathComponent("ApplicationThirdPartyNotices.txt"),
            atomically: true, encoding: .utf8)
        var usedDevelopment = false
        let options = ApplicationAboutPanel.options(applicationName: "Copied", applicationBundle: app) {
            usedDevelopment = true
            return app
        }
        XCTAssertEqual(
            (options[.credits] as? NSAttributedString)?.string,
            ApplicationAboutPanel.origin + "\n\n" + license + "\n\nDust3D Authors\n\nEmbedded authors"
                + "\n\nDust3D Contributors\n\nEmbedded contributors\n\nDust3D Supporters\n\nEmbedded supporters"
                + "\n\nThird-Party Licenses\n\nEmbedded notices")
        XCTAssertFalse(usedDevelopment)
    }

    func testMissingPackagedResourcesNeverConsultPotentiallyUnavailableBuildBundle() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let app = try resourceFixture(at: root.appendingPathComponent("Copied.app"), identifier: "test.missing")
        var usedDevelopment = false
        let options = ApplicationAboutPanel.options(applicationName: "Copied", applicationBundle: app) {
            usedDevelopment = true
            return app
        }
        XCTAssertFalse(usedDevelopment)
        XCTAssertTrue(((options[.credits] as? NSAttributedString)?.string ?? "").contains("missing"))
    }

    func testCommandLineAboutCanUseDevelopmentResources() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let command = try resourceFixture(at: root.appendingPathComponent("Command.bundle"), identifier: "test.command")
        let development = try resourceFixture(
            at: root.appendingPathComponent("Development.bundle"), identifier: "test.development")
        try "Development license".write(
            to: try XCTUnwrap(development.resourceURL).appendingPathComponent("ApplicationLicense.txt"),
            atomically: true, encoding: .utf8)
        var usedDevelopment = false
        let options = ApplicationAboutPanel.options(applicationName: "Command", applicationBundle: command) {
            usedDevelopment = true
            return development
        }
        XCTAssertTrue(usedDevelopment)
        XCTAssertTrue(((options[.credits] as? NSAttributedString)?.string ?? "").contains("Development license"))
    }

    private func resourceFixture(at url: URL, identifier: String) throws -> Bundle {
        try FileManager.default.createDirectory(
            at: url.appendingPathComponent("Contents/Resources"), withIntermediateDirectories: true)
        let info: [String: Any] = [
            "CFBundleIdentifier": identifier, "CFBundlePackageType": url.pathExtension == "app" ? "APPL" : "BNDL",
        ]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(
            to: url.appendingPathComponent("Contents/Info.plist"))
        return try XCTUnwrap(Bundle(url: url))
    }

    func testAboutUsesExactBundledLicenseAndQANameWhileLeavingVersionDefaultsToAppKit() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let license = try String(contentsOf: root.appendingPathComponent("LICENSE"), encoding: .utf8)
        let options = ApplicationAboutPanel.options(applicationName: "Mote3D QA")
        XCTAssertEqual(options[.applicationName] as? String, "Mote3D QA")
        XCTAssertTrue((options[.credits] as? NSAttributedString)?.string.contains(license) == true)
        XCTAssertEqual(
            options[NSApplication.AboutPanelOptionKey(rawValue: "Copyright")] as? String,
            "Copyright (c) 2018 Dust3D Project")
        XCTAssertNil(options[.applicationVersion])
        XCTAssertNil(options[.version])
    }

    func testCreditsRetainExactRootAttributionListsOffline() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let license = try String(contentsOf: root.appendingPathComponent("LICENSE"), encoding: .utf8)
        let authors = try String(contentsOf: root.appendingPathComponent("AUTHORS"), encoding: .utf8)
            .replacingOccurrences(of: "\r\n", with: "\n")
        let contributors = try String(contentsOf: root.appendingPathComponent("CONTRIBUTORS"), encoding: .utf8)
        let supporters = try String(contentsOf: root.appendingPathComponent("SUPPORTERS"), encoding: .utf8)
        let noticesURL = root.appendingPathComponent("Sources/Dust3DRendering/ApplicationThirdPartyNotices.txt")
        let notices = try String(contentsOf: noticesURL, encoding: .utf8)
        let options = ApplicationAboutPanel.options(applicationName: "Mote3D Viewer")
        XCTAssertEqual(
            (options[.credits] as? NSAttributedString)?.string,
            "Mote3D is an independent product that began as a fork of Dust3D.\n\n" + license
                + "\n\nDust3D Authors\n\n" + authors + "\n\nDust3D Contributors\n\n" + contributors
                + "\n\nDust3D Supporters\n\n" + supporters + "\n\nThird-Party Licenses\n\n" + notices)
    }

    func testMissingAttributionResourcesRemainVisible() {
        let options = ApplicationAboutPanel.options(applicationName: "Mote3D Viewer", licenseURL: nil)
        let credits = (options[.credits] as? NSAttributedString)?.string ?? ""
        XCTAssertTrue(credits.contains("the bundled ApplicationAuthors.txt file is missing"))
        XCTAssertTrue(credits.contains("the bundled ApplicationContributors.txt file is missing"))
        XCTAssertTrue(credits.contains("the bundled ApplicationSupporters.txt file is missing"))
        XCTAssertTrue(credits.contains("the bundled ApplicationThirdPartyNotices.txt file is missing"))
    }

    func testUnreadableCreditsRetainEachResourceAndReadFailureCause() throws {
        let missing = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        let cause: String
        do {
            _ = try String(contentsOf: missing, encoding: .utf8)
            return XCTFail("The unique absent resource unexpectedly exists")
        } catch {
            cause = error.localizedDescription
        }
        let options = ApplicationAboutPanel.options(
            applicationName: "Mote3D Viewer", licenseURL: missing, authorsURL: missing, contributorsURL: missing,
            supportersURL: missing, thirdPartyNoticesURL: missing)
        let credits = (options[.credits] as? NSAttributedString)?.string ?? ""
        for resource in [
            "ApplicationLicense.txt", "ApplicationAuthors.txt", "ApplicationContributors.txt",
            "ApplicationSupporters.txt", "ApplicationThirdPartyNotices.txt",
        ] {
            XCTAssertTrue(credits.contains("Unable to read \(resource): \(cause)"))
        }
    }

    func testCurrentGraphQABundleKeepsItsQADistinctionInNativeAbout() {
        let name = BuildIdentityPresentation.applicationName(
            bundleIdentifier: "com.dalbrecht.mote3d.graph-stack-qa", fallback: "Mote3D")
        XCTAssertEqual(name, "Mote3D QA")
        let options = ApplicationAboutPanel.options(applicationName: name)
        XCTAssertEqual(options[.applicationName] as? String, "Mote3D QA")
    }

    func testMissingLicenseIsVisibleInsteadOfSilentlyDroppingAttribution() {
        let options = ApplicationAboutPanel.options(applicationName: "Mote3D Viewer", licenseURL: nil)
        let credits = (options[.credits] as? NSAttributedString)?.string ?? ""
        XCTAssertTrue(credits.contains("ApplicationLicense.txt"))
        XCTAssertTrue(credits.contains("missing"))
    }
}
