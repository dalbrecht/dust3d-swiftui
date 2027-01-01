import Foundation

/// Numeric rules for one part's hollow thickness.
package enum PartHollowThickness {
    /// Accept solid endpoints and any cavity whose inner wall stays distinct at mesh precision.
    package static func isValid(_ value: Double) -> Bool {
        guard EngineScalar.isValid(value, in: 0...1) else { return false }
        // The core scales the inner wall by 1 - thickness; a scale that rounds to 1 would overlap the outer wall.
        return value == 0 || Float(1 - value) < 1
    }

    /// Parse typed input, ignoring surrounding whitespace.
    package static func parse(_ text: String) -> Double? {
        guard let value = EngineScalar.parse(text.trimmingCharacters(in: .whitespacesAndNewlines), in: 0...1),
            isValid(value)
        else { return nil }
        return value
    }

    /// The solid endpoint a Qt save would turn this cavity into, or nil when Qt keeps a cavity.
    package static func solidEndpointAfterQtSave(_ text: String) -> Int? {
        guard let value = parse(text), value != 0, value != 1 else { return nil }
        let stored = Double(Float(value))
        // Qt checks the stored float against a double-precision threshold.
        if stored < 0.01 { return 0 }
        // Qt writes six decimals, so a stored float just below 1 is saved as 1.000000.
        return String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), stored) == "1.000000" ? 1 : nil
    }
}
