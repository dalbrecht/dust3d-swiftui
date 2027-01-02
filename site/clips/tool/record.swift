// record <out.mp4> <most seconds> <window title>: records one Mote3D window, even behind others.
// Stops when <out.mp4>.stop exists or the time is up. Needs Screen Recording permission.
import AppKit
import ScreenCaptureKit

final class Events: NSObject, SCRecordingOutputDelegate, SCStreamDelegate {
    func recordingOutputDidStartRecording(_ output: SCRecordingOutput) {
        print("started", Date().timeIntervalSince1970)
        fflush(stdout)
    }
    func recordingOutput(_ output: SCRecordingOutput, didFailWithError error: Error) { fail("recording failed: \(error)") }
    func stream(_ stream: SCStream, didStopWithError error: Error) { fail("recording stopped: \(error)") }
}
func fail(_ message: String) -> Never {
    print(message)
    exit(1)
}

_ = NSApplication.shared
guard CGPreflightScreenCaptureAccess() else {
    fail("Turn on Screen Recording for the app that runs this, in System Settings > Privacy & Security.")
}
let path = CommandLine.arguments[1], most = Double(CommandLine.arguments[2])!, title = CommandLine.arguments[3]
let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
guard
    let window = content.windows.first(where: {
        $0.owningApplication?.bundleIdentifier == "com.dalbrecht.mote3d" && $0.title == title && $0.frame.width > 700
    })
else { fail("no window called \(title)") }

let settings = SCStreamConfiguration()
settings.width = Int(window.frame.width) * 2
settings.height = Int(window.frame.height) * 2
settings.minimumFrameInterval = CMTime(value: 1, timescale: 60)
settings.showsCursor = false
settings.ignoreShadowsSingleWindow = true
let events = Events()
let stream = SCStream(filter: SCContentFilter(desktopIndependentWindow: window), configuration: settings, delegate: events)
let file = SCRecordingOutputConfiguration()
file.outputURL = URL(fileURLWithPath: path)
file.outputFileType = .mp4
file.videoCodecType = .h264
let output = SCRecordingOutput(configuration: file, delegate: events)
try await stream.addRecordingOutput(output)
try await stream.startCapture()
let end = Date().addingTimeInterval(most)
while Date() < end, !FileManager.default.fileExists(atPath: path + ".stop") { try await Task.sleep(for: .milliseconds(50)) }
try await stream.stopCapture()
try await Task.sleep(for: .milliseconds(500))
try? FileManager.default.removeItem(atPath: path + ".stop")
