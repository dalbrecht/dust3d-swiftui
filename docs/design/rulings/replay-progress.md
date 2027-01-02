---
id: replay-progress
noun: Replay progress
status: ruled
owner: system
cells:
  macos: "Empty, ready, playing and complete are distinct; automatic playback speaks only when it finishes."
assertions:
  - kind: unit-test
    ref: "WorkflowReplayPresentationTests.testPlaybackDistinguishesEmptyReadyInProgressAndComplete"
    platform: macos
  - kind: unit-test
    ref: "WorkflowReplayStepAnnouncementTests.testAutomaticPlaybackAnnouncesOnlyCompletionInActiveWindow"
    platform: macos
---

On @screen:replay.main, VoiceOver is not interrupted at every step while the replay runs by itself.
