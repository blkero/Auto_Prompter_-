# BLKero Prompter Development Notes

## Product

BLKero Prompter is a landscape-only iPhone/iPad teleprompter for simplified Chinese scripts. The core product idea is not full speech transcription. It predicts reading progress and uses Apple Speech recognition, or a future small model, only to correct the reading position.

Current development build: `0.5.2 (12)`.

Distribution is currently paused. The Apple account available in Xcode is a free Personal Team, which can run local device builds but cannot upload to App Store Connect or TestFlight. The validated universal iPhone/iPadOS archive has been saved for later release.

## Main User Flow

1. Create, select, edit, or paste a script in the editor. iPad keeps the split editor beside the teleprompter; iPhone uses a full-screen landscape editor to avoid keyboard compression.
2. Adjust font size, speed, line spacing, content width, focus position, mirror mode, countdown, voice-follow mode, and silence-pause mode.
3. Start playback with the play button or by double-tapping the teleprompter canvas.
4. During playback or countdown, controls hide so only the prompter content remains visible.
5. Pause and scroll the script manually. The sentence crossing the center progress line becomes the current sentence.
6. Start again to continue from that sentence.

## Architecture

- `SmartPrompterApp.swift`: SwiftUI application entry.
- `ContentView.swift`: main shell. It owns one `TeleprompterViewModel`. iPad uses a split view with the editor beside the teleprompter. iPhone uses a landscape full-screen teleprompter, compact bottom controls, and a full-screen script editor.
- `TeleprompterView.swift`: read-only teleprompter surface. Handles current sentence display, center progress line, manual scroll seeking, countdown overlay, mirror transform, and automatic scroll-to-current behavior.
- `ControlPanelView.swift`: playback and settings controls. It switches to a compact layout when the vertical size class is compact, which is the normal iPhone landscape case.
- `TeleprompterViewModel.swift`: state coordinator. Owns the script document library, active script, segments, settings, playback state, countdown, reading offset, active segment, speech updates, adaptive speed, silence handling, smart jumps, and correction logic.
- `TeleprompterSettings.swift`: `Codable` settings model plus `SettingsStore`.
- `ScriptDocument.swift`: `Codable` script document model plus `ScriptDocumentStore` for local document persistence.
- `ScriptSegmenter.swift`: splits scripts into sentence-like `ScriptSegment` values.
- `FuzzyScriptAligner.swift`: fuzzy-aligns recognized text to the source script and returns a script offset plus confidence.
- `SpeechTrackingEngine.swift`: protocol for any speech-following implementation.
- `AppleSpeechTrackingEngine.swift`: current production speech-following implementation. It uses `AVAudioEngine` for microphone capture and `SFSpeechRecognizer(locale: zh-CN)` for partial Mandarin recognition.
- `MockSpeechTrackingEngine.swift`: simulated recognizer retained for offline UX testing.
- `ModelSpeechTrackingEngine.swift`: placeholder for a future Core ML or other on-device model implementation.

## Settings Persistence

`TeleprompterSettings` is `Codable`. `SettingsStore` saves the complete settings object to `UserDefaults` under:

```text
teleprompter.settings.v1
```

`TeleprompterViewModel` loads settings in `init` and saves them in the `settings` property observer. Any UI control bound to `viewModel.settings` is persisted automatically.

Settings decoding uses `decodeIfPresent` defaults so future added fields do not force old saved settings back to factory defaults.

## Script Document Persistence

`ScriptDocumentStore` saves local scripts with `UserDefaults` keys:

```text
script.documents.v1
script.activeDocumentID.v1
```

The store caps saved documents at `ScriptDocumentStore.maximumDocumentCount`, currently `100`. Documents are sorted by `updatedAt` so recently edited scripts remain at the top of the editor list. If no saved document exists, the app creates one default sample document.

The editor is implemented by `ScriptEditorView` inside `ContentView.swift`. The same editor is used on iPad and iPhone, but it adapts by vertical size class:

- Compact vertical size, typically iPhone landscape: document list on the left and text editor on the right in a full-screen cover.
- Regular vertical size, typically iPad: document list above the text editor in the existing split workspace.

This full-screen iPhone editor prevents the software keyboard from shrinking the text input until the typed script becomes unreadable. It also adds a keyboard toolbar button to dismiss the keyboard during editing.

In `0.4.1`, compact iPhone editing has a focused keyboard mode. When the text editor is focused in landscape, the document list and nonessential title area are hidden so the remaining visible space is reserved for the script text area and editor actions. The editor also exposes paste and clear-all actions both in the header and in the keyboard toolbar, so users can import text even when the system edit menu is hard to access.

In `0.4.2`, the compact editor was changed again after real-device testing showed that replacing the editor tree when `TextEditor` gained focus could make paste, clear, and new-document actions unstable on iPhone. The compact editor now keeps one stable `TextEditor` in place and uses a top document menu for script creation and switching. Direct manual text editing remains available.

In `0.4.3`, compact iPhone editing gained a manage/edit toggle. Edit mode keeps the stable `TextEditor`; manage mode replaces the editor area with the full `documentList`, exposing the existing delete buttons on iPhone so old scripts can be removed without relying on the iPad layout.

## Playback Model

Playback uses prediction plus correction:

- A 0.1 second ticker advances `readingOffset` by `spokenCharactersPerSecond * scrollSpeed * adaptiveSpeedMultiplier * silenceSpeedMultiplier * tickInterval`.
- Speech updates from `AppleSpeechTrackingEngine` are aligned with `FuzzyScriptAligner`.
- `TeleprompterViewModel` treats predicted scrolling as the primary source of progress. Speech recognition is a correction signal, not the main driver.
- Voice following has four states: stable follow, brief pause, waiting for voice, and recovery.
- Stable follow uses a small search window near the predicted reading position. It accepts only local corrections and ignores suspicious forward matches.
- Repeated failed local matches are required before recovery mode expands the search window.
- Recovery requires repeated confirmation, or very high confidence, and moves forward in bounded steps instead of jumping several lines at once.
- If no usable speech arrives for a short pause, scrolling slows down. After a longer pause, scrolling stops while the recognizer continues listening.
- `AppleSpeechTrackingEngine` also emits microphone-level voice activity updates from the audio tap. This lets the view model detect speech recovery before Apple Speech has returned text.
- Observed recognition progress is used to smooth `adaptiveSpeedMultiplier`, so prediction can follow faster or slower speakers without requiring constant manual speed changes.
- During playback, active segment updates are monotonic to avoid jumping back to the beginning.

`FuzzyScriptAligner` now uses a `ScriptAlignmentIndex` created when the script changes. Alignment uses both normalized character similarity and Mandarin phonetic similarity through system string transforms, so common homophone or near-sound recognition errors are less likely to lose the current location.

The aligner accepts `ScriptAlignmentSearchOptions` so the view model can use conservative windows in stable follow and larger windows only in recovery. Mandarin phonetic matching is intentionally kept as an auxiliary boost, not a reason to jump far by itself.

`AppleSpeechTrackingEngine` restarts its recognition request periodically during long sessions to reduce the chance of system speech recognition stopping after an extended continuous capture.

## Speech Permissions

The app uses generated Info.plist build settings for microphone and speech recognition permission prompts:

```text
NSSpeechRecognitionUsageDescription = 用于把朗读语音转换为文本片段，以便高亮和滚动跟随当前朗读位置。
NSMicrophoneUsageDescription = 用于监听朗读进度并自动跟随播放头。
```

On first launch after installing a speech-enabled build, iOS/iPadOS must be allowed to use both Microphone and Speech Recognition.

## Manual Seeking

`TeleprompterView` measures each segment frame in a named coordinate space. A yellow progress line is drawn at `settings.focusPosition`. While paused, dragging the scroll view updates the active segment to the segment nearest the progress line. When dragging ends, the scroll view snaps the active segment back to the focus anchor.

Manual seeking is disabled while playing or counting down.

## Platform And Orientation

The Xcode target is Universal with `TARGETED_DEVICE_FAMILY = "1,2"`. The generated Info.plist keys restrict both iPhone and iPad to:

```text
UIInterfaceOrientationLandscapeLeft
UIInterfaceOrientationLandscapeRight
```

`UIRequiresFullScreen` is enabled so the iPad build can remain landscape-only instead of participating in multitasking layouts that require broader orientation support.

## TestFlight Preparation

Personal developer TestFlight documentation lives in:

```text
docs/TESTFLIGHT_PERSONAL_BETA_RELEASE.md
docs/TESTFLIGHT_RELEASE_NOTES_0.3.2.md
```

The last frozen TestFlight preparation build used:

```text
MARKETING_VERSION = 0.3.2
CURRENT_PROJECT_VERSION = 5
CFBundleDisplayName = BLKero Prompter
PRODUCT_BUNDLE_IDENTIFIER = com.blkero.prompter
ITSAppUsesNonExemptEncryption = NO
```

The bundle identifier has been moved to the long-term brand identifier `com.blkero.prompter`. The same Bundle ID must be used when creating the App Store Connect app record.

`ContentView` reads the visible version text from `Bundle.main.infoDictionary`, so future version bumps should be made in the Xcode build settings only.

Archive verification for this personal beta candidate:

```text
Command: xcodebuild archive
Result: ARCHIVE SUCCEEDED
Archive: /private/tmp/BLKeroPrompter-0.3.2-5.xcarchive
Project-saved archive: releases/0.3.2-5/BLKeroPrompter-0.3.2-5.xcarchive
Organizer archive: ~/Library/Developer/Xcode/Archives/2026-04-29/BLKeroPrompter-0.3.2-5.xcarchive
Signing observed locally: Apple Development profile for `com.blkero.prompter`
```

If App Store Connect upload fails from Xcode Organizer, confirm that `com.blkero.prompter` exists in Certificates, Identifiers & Profiles and that the App Store Connect app record is using the same Bundle ID.

Current distribution blocker:

```text
Xcode Organizer upload error:
Team "<Personal Team>" is not enrolled in the Apple Developer Program.
```

Next release step is Apple Developer Program enrollment. Until then, keep using local Xcode/device testing. After enrollment, select the paid personal developer Team, create or confirm the App Store Connect app record for `com.blkero.prompter`, then create a fresh archive or reuse the saved archive.

The active development build after the Apple Speech tracking update uses:

```text
MARKETING_VERSION = 0.5.2
CURRENT_PROJECT_VERSION = 12
PRODUCT_BUNDLE_IDENTIFIER = com.blkero.prompter
```

## Future Model Integration

The current production implementation is `AppleSpeechTrackingEngine`. If the project later returns to a custom on-device model, add a new implementation of `SpeechTrackingEngine` and switch the default engine in `TeleprompterViewModel`.

Preferred pipeline:

1. Capture microphone audio as 16 kHz mono.
2. Apply VAD.
3. Run a small Mandarin CTC model that outputs pinyin or approximate characters.
4. Feed partial results as `SpeechTrackingUpdate`.
5. Keep using `FuzzyScriptAligner` and the existing prediction-correction logic.

The model does not need perfect transcription; it only needs enough signal to locate the current script position.
