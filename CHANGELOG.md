# Changelog

## 0.5.2

- Reworked voice following into a teleprompter-first state machine: stable follow, brief pause, waiting for voice, and recovery.
- Limited normal alignment to a nearby dynamic search window so ordinary recognition updates cannot jump several lines ahead.
- Added suspicious-forward filtering; repeated misses are required before the app enters recovery mode.
- Changed recovery to require repeated confirmation or very high confidence, then restore position in bounded steps instead of one large jump.
- Reduced Mandarin phonetic matching influence in weak character-match cases to lower homophone false positives.
- Bumped the version to `0.5.2` and build number to `12`.

## 0.5.1

- Added microphone-level voice activity updates from `AppleSpeechTrackingEngine` so silence and speech recovery no longer depend only on returned transcript text.
- Added mixed character and Mandarin phonetic fuzzy matching to improve alignment tolerance when Apple Speech returns homophones or near-sounding words.
- Added a reusable script alignment index that is rebuilt when the script changes instead of normalizing the whole script on every recognition update.
- Added soft forward acceleration while a later segment is suspected, making large forward corrections feel less abrupt before the jump is confirmed.
- Bumped the version to `0.5.1` and build number to `11`.

## 0.5.0

- Added `AppleSpeechTrackingEngine` using the device microphone, `AVAudioEngine`, and Apple Speech `zh-CN` recognition.
- Added speech recognition and microphone usage descriptions for the system permission prompts.
- Replaced the default mock speech engine with the real Apple Speech tracking engine while keeping the mock implementation for local testing.
- Added silence-aware scrolling: long pauses slow or stop the predicted scroll while speech tracking remains active.
- Added smart forward jumping when recognition confirms that the reader has moved into a later segment.
- Added adaptive scroll speed correction based on observed reading progress.
- Expanded the fuzzy aligner forward search window so early reads of the next paragraph can be matched more reliably.
- Made settings decoding tolerate newly added fields so older saved settings do not reset unexpectedly.
- Bumped the version to `0.5.0` and build number to `10`.

## 0.4.3

- Added an iPhone landscape manage/edit toggle for script documents.
- Exposed the full document list in compact manage mode so historical scripts can be selected and deleted.
- Kept direct text editing, paste, clear, and new-document actions available in the compact editor flow.
- Bumped the version to `0.4.3` and build number to `9`.

## 0.4.2

- Fixed iPhone landscape editor instability when using paste, clear-all, and new-document actions.
- Replaced the focus-swapping compact editor with a stable single editor layout so direct text editing remains available.
- Kept paste, clear-all, new document, and document switching available in the compact editor header.
- Stopped reordering the in-memory document list on every text edit to reduce SwiftUI state churn while editing.
- Bumped the version to `0.4.2` and build number to `8`.

## 0.4.1

- Added paste and clear-all actions to the script editor.
- Added the same paste, clear-all, and dismiss-keyboard controls to the keyboard toolbar.
- Improved iPhone landscape editing by switching to a minimal focused editor while the keyboard is open, hiding the document list and nonessential header space.
- Bumped the version to `0.4.1` and build number to `7`.

## 0.4.0

- Added script document management with new, select, and delete actions.
- Persisted up to 100 script documents locally through `UserDefaults`.
- Remembered the last active script document across launches.
- Reworked the iPhone landscape editor as a full-screen editing flow so the keyboard no longer squeezes the script text area out of view.
- Added a keyboard toolbar action for dismissing the keyboard while editing.
- Bumped the version to `0.4.0` and build number to `6`.

## 0.3.2

- Prepared the app for personal developer TestFlight external beta testing.
- Bumped the version to `0.3.2` and build number to `5`.
- Changed the Bundle ID to `com.blkero.prompter`.
- App version display now reads from the generated bundle metadata instead of hard-coded UI text.
- Added the non-exempt encryption declaration as `NO` because the app does not currently use custom encryption.
- Added personal TestFlight beta documentation and release notes under `docs/`.
- Saved the validated universal iPhone/iPadOS archive under `releases/0.3.2-5/`.
- Paused TestFlight distribution because the current Apple account is a free Personal Team and is not enrolled in the paid Apple Developer Program.

## 0.3.0

- Changed the target to a Universal iPhone/iPad app.
- Locked supported orientations to landscape left and landscape right on both iPhone and iPad.
- Enabled full-screen requirement so the landscape-only iPad experience is consistent.
- Added an iPhone landscape layout with a full-screen teleprompter canvas, compact bottom controls, and an editor sheet.
- Kept the existing iPad split-view editing and prompting workflow.

## 0.2.0

- Renamed the app to `BLKero Prompter`.
- Added developer information in the editor sidebar.
- Added a generated iPadOS app icon.
- Added immersive playback: controls hide while playing or counting down.
- Added double-tap playback toggle on the teleprompter canvas.
- Added a center progress line for manual positioning.
- Added paused manual seeking: scroll the script so a sentence crosses the progress line to jump to it.
- Added controls for script width and focus position.
- Added countdown options and reset-to-start.
- Added persistent teleprompter settings via `UserDefaults`.

Persisted settings:

- Font size
- Scroll speed
- Line spacing
- Content width
- Focus position
- Voice-follow toggle
- Mirror toggle
- Countdown seconds and other settings in `TeleprompterSettings` are encoded together for forward-compatible loading.

## 0.1.0

- Created the first iPad SwiftUI prototype.
- Added script editing and automatic sentence segmentation.
- Added teleprompter playback, pause, reset, current sentence highlighting, and read-text dimming.
- Added predictive playback plus mock speech-following correction.
- Added `SpeechTrackingEngine` so the mock engine can later be replaced by a distilled on-device Mandarin model.
