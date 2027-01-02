#if MOTE3D_EXPERIMENTAL_FISH_IDLE && MOTE3D_EXPERIMENTAL_GENERATED_RIG
    import Dust3DDocument
    import Dust3DEditorModel
    import Dust3DKit
    import Foundation
    import XCTest

    @testable import Dust3DEditor

    @MainActor
    final class NativeAnimationBridgeTests: XCTestCase {
        func testAuthoredFishClipsProduceOwnedSkinnedFramesThroughNativeService() async throws {
            let document = try Dust3DDocument(snapshotXML: Data(fishXML.utf8))
            let snapshot = try await EditorSession().open(data: document.encoded())
            let loader = ExperimentalFishIdleClipService()
            for animation in try document.animations() {
                let request = EditorStore.AnimationPlaybackRequest(
                    fileIdentity: UUID(), rig: GeneratedRigPreviewRequest(snapshot: snapshot),
                    animation: animation, queryID: UUID())
                let source = SuppliedAnimationSource(playbackRequest: request, rigRevision: UUID())
                let clip = try await loader.load(
                    source: source, includePCM: true,
                    limits: FishIdleCopyLimits(
                        nativeBytes: 64 * 1024 * 1024, swiftBytes: 64 * 1024 * 1024,
                        combinedBytes: 128 * 1024 * 1024))
                XCTAssertEqual(clip.source, source)
                let preview = SuppliedAnimationPreview()
                let lease = preview.install(clip)
                let result = await preview.sample(.scrub(0.375), lease: lease, currentSource: { source })
                let frame = try XCTUnwrap(result).get()
                XCTAssertEqual(frame.position.sampleIndex, 3)
                XCTAssertEqual(frame.lease, lease)
                XCTAssertFalse(frame.mesh.vertices.isEmpty)
                XCTAssertTrue(
                    frame.mesh.vertices.allSatisfy {
                        $0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite
                    })
                preview.stop()
            }
        }

        func testFbxExportsExactlySelectedAuthoredStacksInRequestedOrder() async throws {
            let namedTitle = "  Café 🐟  "
            let xml = fishXML.replacingOccurrences(
                of: "<animation id='idle'", with: "<animation id='idle' name='\(namedTitle)'"
            )
            .replacingOccurrences(
                of: "</animations>",
                with:
                    "<animation id='unselected' name='Excluded stack' type='FishIdle' durationSeconds='1' frameCount='8'/></animations>"
            )
            let document = try Dust3DDocument(snapshotXML: Data(xml.utf8))
            let snapshot = try await EditorSession().open(data: document.encoded())
            let request = GeneratedRigPreviewRequest(snapshot: snapshot)
            let animations = try document.animations()
            let named = try XCTUnwrap(animations.first { $0.id == "idle" })
            let unnamed = try XCTUnwrap(animations.first { $0.id == "swim" })
            // The service must resolve titles from its archive, not caller-side metadata.
            let misleadingDocument = try Dust3DDocument(
                snapshotXML: Data(xml.replacingOccurrences(of: namedTitle, with: "Misleading UI title").utf8))
            let misleading = try XCTUnwrap(misleadingDocument.animations().first { $0.id == named.id })
            XCTAssertEqual(misleading.type, named.type)
            let service = ExperimentalFishIdleFbxService()
            // Match the actual combined-export controls, including native atlas preparation.
            let limits = FishIdleCopyLimits(
                nativeBytes: 256 * 1024 * 1024, swiftBytes: 64 * 1024 * 1024,
                combinedBytes: 256 * 1024 * 1024)
            for (selected, expected) in [
                ([misleading], [Data(namedTitle.utf8)]),
                ([unnamed, misleading], [Data(unnamed.id.utf8), Data(namedTitle.utf8)]),
            ] {
                let data = try await service.encode(rig: request, animations: selected, limits: limits)
                let stacks = try FbxAnimationStackInspector.inspect(data)
                XCTAssertEqual(stacks.map(\.titleUTF8), expected)
                XCTAssertEqual(Set(stacks.map(\.objectID)).count, selected.count)
                XCTAssertTrue(stacks.allSatisfy { $0.objectID > 0 })
                XCTAssertFalse(stacks.contains { $0.titleUTF8 == Data("Excluded stack".utf8) })
            }
        }

        func testFbxRejectsNativeBudgetBelowRetainedBakeReservations() async throws {
            let document = try Dust3DDocument(snapshotXML: Data(fishXML.utf8))
            let snapshot = try await EditorSession().open(data: document.encoded())
            let animation = try XCTUnwrap(document.animations().first { $0.id == "idle" })
            do {
                _ = try await ExperimentalFishIdleFbxService().encode(
                    rig: GeneratedRigPreviewRequest(snapshot: snapshot), animations: [animation],
                    limits: FishIdleCopyLimits(
                        nativeBytes: 64 * 1024 * 1024, swiftBytes: 64 * 1024 * 1024,
                        combinedBytes: 128 * 1024 * 1024))
                XCTFail("Expected the native retained-bake quota to reject this budget")
            } catch let error as MeshLoadingError {
                XCTAssertEqual(error.status, 4, error.localizedDescription)
            }
        }

        func testRiggedDocumentExportsAsGLBWithMatchingClipsInOrder() async throws {
            let mixed = fishXML.replacingOccurrences(
                of: "</animations>",
                with: "<animation id='foreign' name='Bird trot' type='BirdWalk' durationSeconds='1'/></animations>")
            let archive = try Dust3DDocument(snapshotXML: Data(mixed.utf8)).encoded()
            let output = try await EditorModelExportEncoder().encode(archive: archive, format: .glb)
            XCTAssertEqual(output.warning, "Left out animations that do not fit the Fish rig: Bird trot.")
            let json = try glbJSON(output.bytes)
            let animations = try XCTUnwrap(json["animations"] as? [[String: Any]])
            XCTAssertEqual(animations.map { $0["name"] as? String }, ["idle", "swim"])
            let skin = try XCTUnwrap((json["skins"] as? [[String: Any]])?.first)
            let joints = try XCTUnwrap(skin["joints"] as? [Int])
            XCTAssertEqual((animations[0]["channels"] as? [Any])?.count, joints.count * 2)
            XCTAssertFalse(try XCTUnwrap(json["images"] as? [Any]).isEmpty)
        }

        func testRigWithoutClipsExportsItsSkeletonAndUnriggedDocumentDoesNot() async throws {
            var xml = fishXML
            let start = try XCTUnwrap(xml.range(of: "<animations>")).lowerBound
            let end = try XCTUnwrap(xml.range(of: "</animations>")).upperBound
            xml.removeSubrange(start..<end)
            let encoder = EditorModelExportEncoder()
            let rigged = try await encoder.encode(
                archive: Dust3DDocument(snapshotXML: Data(xml.utf8)).encoded(), format: .glb)
            XCTAssertTrue(rigged.warning.isEmpty)
            let json = try glbJSON(rigged.bytes)
            XCTAssertNotNil(json["skins"])
            XCTAssertNil(json["animations"])
            let model = try await encoder.encode(
                archive: Dust3DDocument(snapshotXML: Data(xml.utf8)).encoded(), format: .fbxTextured)
            XCTAssertTrue(model.warning.contains("has no rig"), model.warning)
            XCTAssertTrue(try FbxAnimationStackInspector.inspect(model.bytes).isEmpty)
            for (rig, isRigged) in [("None", false), ("Dragon", true)] {
                let archive = try Dust3DDocument(
                    snapshotXML: Data(xml.replacingOccurrences(of: "rigType='Fish'", with: "rigType='\(rig)'").utf8)
                ).encoded()
                do {
                    let output = try await encoder.encode(archive: archive, format: .glb)
                    XCTAssertFalse(isRigged, "An unknown rig must not be dropped")
                    XCTAssertNil(try glbJSON(output.bytes)["skins"])
                } catch let error as EditorModelExportError {
                    XCTAssertEqual(error, .unknownRig("Dragon"))
                }
                guard isRigged else { continue }
                do {
                    _ = try await encoder.encode(archive: archive, format: .fbxTextured)
                    XCTFail("Textured FBX must not drop an unknown rig")
                } catch let error as EditorModelExportError {
                    XCTAssertEqual(error, .unknownRig("Dragon"))
                }
            }
        }

        func testTexturedFBXOfRiggedDocumentKeepsItsClips() async throws {
            let archive = try Dust3DDocument(snapshotXML: Data(fishXML.utf8)).encoded()
            let output = try await EditorModelExportEncoder().encode(archive: archive, format: .fbxTextured)
            XCTAssertTrue(output.warning.isEmpty)
            XCTAssertEqual(
                try FbxAnimationStackInspector.inspect(output.bytes).map(\.titleUTF8),
                [Data("idle".utf8), Data("swim".utf8)])
        }

        func testRiggedDocumentKeepsItsImportedModelInBothFormats() async throws {
            let part = identity(300)
            // Two nodes give the model a length. One node would flatten it.
            let nodes = [(301, "0"), (303, ".6")].map { id, y in
                "<node id='\(identity(id))' partId='\(part)' x='1' y='\(y)' z='0' radius='.2'/>"
            }.joined()
            let edge =
                "<edge id='\(identity(304))' partId='\(part)' from='\(identity(301))' to='\(identity(303))'/>"
            let component = "<component id='\(identity(302))' linkDataType='partId' linkData='\(part)'/>"
            let xml = fishXML.replacingOccurrences(of: "</nodes>", with: nodes + "</nodes>")
                .replacingOccurrences(of: "</edges>", with: edge + "</edges>")
                .replacingOccurrences(of: "</parts>", with: "<part id='\(part)' target='Model'/></parts>")
                .replacingOccurrences(of: "</components>", with: component + "</components>")
            let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Dust3DKitTests/Fixtures/ImportedSurface.ds3")
            let model = try XCTUnwrap(
                Dust3DDocument(data: Data(contentsOf: fixture))
                    .asset(named: "models/{00000300-0000-4000-8000-000000000300}.glb"))
            let archive = try Dust3DDocument(snapshotXML: Data(xml.utf8))
                .applying(.importPartModel(id: part, modelID: "{44444444-4444-4444-8444-444444444444}", glb: model))
                .encoded()

            let glb = try await EditorModelExportEncoder().encode(archive: archive, format: .glb)
            let json = try glbJSON(glb.bytes)
            XCTAssertEqual((json["animations"] as? [Any])?.count, 2)
            XCTAssertNotNil(json["skins"])
            let materials = try XCTUnwrap(json["materials"] as? [[String: Any]])
            XCTAssertEqual(materials.filter { $0["alphaMode"] as? String == "MASK" }.count, 1)
            XCTAssertEqual(materials.count, 2)

            let fbx = try await EditorModelExportEncoder().encode(archive: archive, format: .fbxTextured)
            XCTAssertEqual(
                try FbxAnimationStackInspector.inspect(fbx.bytes).map(\.titleUTF8),
                [Data("idle".utf8), Data("swim".utf8)])
        }

        func testCombinedExportAcceptsGLBModelDestination() async throws {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            let document = try Dust3DDocument(snapshotXML: Data(fishXML.utf8))
            let snapshot = try await EditorSession().open(data: document.encoded())
            let target = try CombinedFishIdleExportTarget(
                snapshot: snapshot, fileIdentity: UUID(),
                surfaces: ["Stone", "Wood", "Sand", "Metal", "Grass", "Water", "Dirt", "Snow"])
            let model = folder.appendingPathComponent("Fish.glb")
            let plan = try target.plan(modelName: "Fish")
            let receipt = await CombinedAnimationPublication.saveNativeFishIdle(
                plan: plan, sources: target.sources, modelDestination: model,
                sourceURL: nil, isCurrent: { true },
                limits: FishIdleCopyLimits(
                    nativeBytes: 256 * 1024 * 1024, swiftBytes: 64 * 1024 * 1024, combinedBytes: 256 * 1024 * 1024))
            XCTAssertNil(receipt.failure.map(\.cause.localizedDescription))
            XCTAssertEqual(receipt.published.first, model)
            XCTAssertEqual((try glbJSON(Data(contentsOf: model))["animations"] as? [Any])?.count, 2)
        }

        private func glbJSON(_ data: Data) throws -> [String: Any] {
            let bytes = [UInt8](data)
            XCTAssertEqual(Array(bytes.prefix(4)), Array("glTF".utf8))
            let length = (0..<4).reduce(0) { $0 | Int(bytes[12 + $1]) << (8 * $1) }
            return try XCTUnwrap(
                JSONSerialization.jsonObject(with: Data(bytes[20..<(20 + length)])) as? [String: Any])
        }

        private func identity(_ value: Int) -> String {
            "{00000000-0000-4000-8000-\(String(format: "%012d", value))}"
        }

        private var fishXML: String {
            // Goldfish body chain from Core's generated PCM fixture, including TailEnd.
            let nodes: [(Double, Double, Double)] = [
                (0, 0.36, 0.04), (0.01, 0.28, 0.12), (0.02, 0.12, 0.18),
                (0.02, -0.05, 0.16), (0.02, -0.2, 0.09), (0.02, -0.3, 0.05),
                (0.02, -0.39, 0.025),
            ]
            let bones = ["Head", "BodyFront", "BodyMid", "BodyRear", "TailStart", "TailEnd"]
            let nodeXML = nodes.enumerated().map { index, node in
                "<node id='\(identity(index + 1))' partId='\(identity(100))' x='0' y='\(node.0)' z='\(node.1)' radius='\(node.2)'/>"
            }.joined()
            let edgeXML = bones.enumerated().map { index, bone in
                "<edge id='\(identity(index + 200))' partId='\(identity(100))' from='\(identity(index + 1))' to='\(identity(index + 2))' boneName='\(bone)'/>"
            }.joined()
            return """
                <canvas rigType='Fish' originX='0' originY='0' originZ='0'>
                  <nodes>\(nodeXML)</nodes><edges>\(edgeXML)</edges>
                  <parts><part id='\(identity(100))' target='Model' rounded='false' subdivided='false'/></parts>
                  <components><component id='\(identity(101))' linkDataType='partId' linkData='\(identity(100))'/></components>
                  <animations>
                    <animation id='idle' type='FishIdle' durationSeconds='1' frameCount='8' driftFactor='3' surfaceMaterial='Water'/>
                    <animation id='swim' type='FishSwim' durationSeconds='1' frameCount='8' surfaceMaterial='Water'/>
                  </animations>
                </canvas>
                """
        }
    }
#endif
