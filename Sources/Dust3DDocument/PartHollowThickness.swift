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

    /// Whether the Qt editor would drop this nonzero thickness when it saves, making the part solid.
    package static func isDroppedByQt(_ text: String) -> Bool {
        guard let value = parse(text), value != 0 else { return false }
        // Qt checks the stored float against a double-precision threshold.
        return Double(Float(value)) < 0.01
    }
}
