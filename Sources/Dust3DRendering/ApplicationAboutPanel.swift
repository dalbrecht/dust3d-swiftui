import AppKit
import Foundation

/// Native application information; immutable build/source diagnostics remain a separate window.
@MainActor public enum ApplicationAboutPanel {
    /// Separates this product from the project it was forked from, whose license and credits follow it.
    static let origin = "Mote3D is an independent product that began as a fork of Dust3D."

    /// Display AppKit's standard panel using the app's packaged icon/version and QA-aware name.
    /// The platform owns the panel's lifecycle. Calling this method is a user interface action.
    public static func show(applicationName: String) {
        NSApplication.shared.orderFrontStandardAboutPanel(options: options(applicationName: applicationName))
    }

    static func options(
        applicationName: String, applicationBundle: Bundle = .main,
        developmentBundle: () -> Bundle = { Bundle.module }
    ) -> [NSApplication.AboutPanelOptionKey: Any] {
        let resources = RenderingResourceBundle.resolve(in: applicationBundle, developmentBundle: developmentBundle)
        return options(
            applicationName: applicationName,
            licenseURL: resources?.url(forResource: "ApplicationLicense", withExtension: "txt"),
            authorsURL: resources?.url(forResource: "ApplicationAuthors", withExtension: "txt"),
            contributorsURL: resources?.url(forResource: "ApplicationContributors", withExtension: "txt"),
            supportersURL: resources?.url(forResource: "ApplicationSupporters", withExtension: "txt"),
            thirdPartyNoticesURL: resources?.url(forResource: "ApplicationThirdPartyNotices", withExtension: "txt"))
    }

    static func options(
        applicationName: String, licenseURL: URL?, authorsURL: URL? = nil, contributorsURL: URL? = nil,
        supportersURL: URL? = nil, thirdPartyNoticesURL: URL? = nil
    ) -> [NSApplication.AboutPanelOptionKey: Any] {
        let license = resourceText(at: licenseURL, resource: "ApplicationLicense.txt", title: "License")
        let authors = resourceText(at: authorsURL, resource: "ApplicationAuthors.txt", title: "Authors")
        let contributors = resourceText(
            at: contributorsURL, resource: "ApplicationContributors.txt", title: "Contributors")
        let supporters = resourceText(at: supportersURL, resource: "ApplicationSupporters.txt", title: "Supporters")
        let thirdPartyNotices = resourceText(
            at: thirdPartyNoticesURL, resource: "ApplicationThirdPartyNotices.txt", title: "Third-party license")
        let credits =
            origin + "\n\n" + license + "\n\nDust3D Authors\n\n" + authors + "\n\nDust3D Contributors\n\n"
            + contributors + "\n\nDust3D Supporters\n\n" + supporters + "\n\nThird-Party Licenses\n\n"
            + thirdPartyNotices
        var result: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: applicationName,
            .credits: NSAttributedString(string: credits),
        ]
        if let copyright = license.split(separator: "\n").first(where: { $0.hasPrefix("Copyright") }) {
            // AppKit documents this additional dictionary key alongside AboutPanelOptionKey.
            result[NSApplication.AboutPanelOptionKey(rawValue: "Copyright")] = String(copyright)
        }
        return result
    }

    private static func resourceText(at url: URL?, resource: String, title: String) -> String {
        guard let url else {
            return
                "\(title) information unavailable: the bundled \(resource) file is missing."
        }
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            return "Unable to read \(resource): \(error.localizedDescription)"
        }
    }
}
