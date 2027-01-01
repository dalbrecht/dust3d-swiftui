import Foundation

/// Assigns an embedded GLB to a part, using Qt's archive spellings.
enum PartModelImport {
    /// Two undo states of one document must fit in the editor's default history budget.
    static let maximumEncodedBytes = 32 * 1024 * 1024
    private static let role = "ImportedModel"

    /// Check the GLB envelope only. The engine decodes geometry and materials.
    static func validateEnvelope(_ glb: Data) throws {
        guard glb.count <= maximumEncodedBytes else { throw DocumentError.limitExceeded }
        func word(_ offset: Int) -> UInt32 {
            (0..<4).reduce(0) { $0 | UInt32(glb[glb.startIndex + offset + $1]) << (8 * $1) }
        }
        guard glb.count >= 20, word(0) == 0x4654_6C67, word(4) == 2, word(8) == glb.count else {
            throw DocumentError.invalidPartModel
        }
    }

    /// A lowercase or uppercase hexadecimal UUID in the braced form Qt writes.
    static func canonicalID(_ text: String) -> String? {
        let bare = text.hasPrefix("{") && text.hasSuffix("}") ? String(text.dropFirst().dropLast()) : text
        guard bare.utf8.count == 36, UUID(uuidString: bare) != nil else { return nil }
        return "{\(bare)}"
    }

    static func assetName(_ canonicalID: String) -> String { "models/\(canonicalID).glb" }

    /// Point one part at a model. A part that changes role leaves boolean combination, as in Qt.
    static func assign(_ model: XMLDocument, partID: String, modelID: String) throws {
        let container = DocumentXML.childElements(model.rootElement(), named: "parts").first
        let parts = container?.elements(forName: "part") ?? []
        guard let part = parts.first(where: { $0.attribute(forName: "id")?.stringValue == partID })
        else { throw DocumentError.missingPart(partID) }
        guard
            !parts.contains(where: {
                $0.attribute(forName: "importedModelId")?.stringValue.flatMap(canonicalID) == modelID
            })
        else { throw DocumentError.conflictingAsset(assetName(modelID)) }
        let changesRole = part.attribute(forName: "target")?.stringValue != role
        set(part, name: "target", value: role)
        set(part, name: "importedModelId", value: modelID)
        guard changesRole else { return }
        for component in PartSplitting.componentElements(model)
        where component.attribute(forName: "linkDataType")?.stringValue == "partId"
            && component.attribute(forName: "linkData")?.stringValue == partID
        {
            _ = ComponentCombination.set(component, mode: .uncombined)
        }
    }

    private static func set(_ element: XMLElement, name: String, value: String) {
        element.removeAttribute(forName: name)
        let attribute = XMLNode(kind: .attribute)
        attribute.name = name
        attribute.stringValue = value
        element.addAttribute(attribute)
    }
}
