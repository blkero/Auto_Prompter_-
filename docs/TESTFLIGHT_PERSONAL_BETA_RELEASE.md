# BLKero Prompter TestFlight Personal Beta Release

## Release Candidate

- App: BLKero Prompter
- Version: 0.3.2
- Build: 5
- Platform: iPhone / iPad
- Orientation: Landscape only
- Bundle ID: `com.blkero.prompter`
- Status: Personal developer TestFlight external beta preparation
- Local archive: `/private/tmp/BLKeroPrompter-0.3.2-5.xcarchive`
- Project-saved archive: `releases/0.3.2-5/BLKeroPrompter-0.3.2-5.xcarchive`
- Distribution state: paused until Apple Developer Program enrollment

## Scope

This build is intended for small-scale TestFlight validation through a personal Apple Developer account. It focuses on teleprompter reading experience, iPhone landscape layout, iPad split-view workflow, settings persistence, manual seeking, and playback controls.

The voice-following feature is still backed by `MockSpeechTrackingEngine`. Do not describe this build as a production-ready real microphone speech-following release.

Distribution is currently paused because the available Xcode Team is a free Personal Team. Free Personal Team signing supports local device testing, but App Store Connect and TestFlight upload require paid Apple Developer Program enrollment.

## External Beta Test Notes

### What To Validate

- App installs and launches from TestFlight on iPhone and iPad.
- The app stays landscape-only on both device families.
- iPhone opens into the full-screen teleprompter layout.
- iPad keeps the editor and teleprompter split-view workflow.
- Double-tap on the teleprompter area starts and pauses playback.
- Controls hide during playback or countdown.
- Reset returns the script to the first sentence.
- Countdown options start playback after the selected delay.
- Font size, speed, line spacing, content width, focus position, mirror mode, and voice-following toggle persist after relaunch.
- While paused, scrolling the script positions the sentence at the center progress line and updates the active sentence.

### Known Limitations

- Voice following is simulated, not real microphone recognition.
- Script persistence is not implemented yet; the app currently starts from the bundled sample script.
- Bundle ID has been moved to the long-term brand identifier: `com.blkero.prompter`.
- The first iPhone direct-install launch required trusting the Apple Development profile in iOS Settings. TestFlight installs should not require this trust step.
- App Store Connect upload is blocked until the Apple ID is enrolled in the paid Apple Developer Program.

## App Store Connect Setup

1. Create or select the app record in App Store Connect.
2. Ensure the app record uses the same Bundle ID as the uploaded archive.
3. Add yourself as the initial tester if available, then add external testers under TestFlight for company colleagues or friends.
4. Upload the archive from Xcode Organizer.
5. Wait for Apple processing to finish.
6. Submit the build for Beta App Review if App Store Connect requires it for external testing.
7. After Beta App Review passes, send testers the TestFlight invitation or public link.

Apple's current TestFlight flow associates uploaded builds by Bundle ID, version number, and build string. TestFlight builds are available for testing for up to 90 days. A personal developer account usually has limited internal team membership, so non-team testers should be treated as external testers.

For a personal Apple Developer account, the Account Holder should perform the first app record setup, Bundle ID selection, archive upload, and external tester configuration.

## Test Information Draft

Use this content in App Store Connect > TestFlight > Test Information.

### Beta App Description

```text
BLKero Prompter 是一款面向 iPhone / iPad 横屏使用的简体中文提词器。本次小范围 TestFlight 测试重点验证横屏提词显示、播放控制、双击开始/暂停、中心进度线手动寻句、倒计时、镜像显示和参数记忆。
```

### What To Test

```text
请重点测试：
1. iPhone 和 iPad 是否始终保持横屏。
2. iPhone 全屏提词布局是否适合拍摄场景。
3. iPad 分栏编辑和提词显示是否正常。
4. 播放、暂停、重置、倒计时、双击开始/暂停是否稳定。
5. 字号、速度、行距、宽度、焦点位置、镜像和语音跟随开关是否能在重启后保持。
6. 暂停后滑动文稿，中心进度线能否准确跳转到目标句。

当前语音跟随仍为模拟引擎，请暂时不要把语音识别准确性作为本轮验收重点。
```

### Feedback Email

```text
填写个人开发者用于接收测试反馈的邮箱。
```

## Xcode Archive Checklist

- Select `Any iOS Device` or a generic iOS destination.
- Use the Release configuration through Product > Archive.
- Confirm archive metadata:
  - Version: `0.3.2`
  - Build: `5`
  - Display name: `BLKero Prompter`
  - Bundle ID: `com.blkero.prompter`
  - Device family: iPhone and iPad
  - Supported orientations: landscape left and landscape right
  - Encryption declaration: non-exempt encryption is disabled
- In Organizer, choose Distribute App > App Store Connect.
- For this stage, choose the App Store Connect upload path, then configure external TestFlight testing in App Store Connect.

Local archive verification completed on 2026-04-29:

```text
xcodebuild archive: succeeded
Archive path: /private/tmp/BLKeroPrompter-0.3.2-5.xcarchive
CFBundleShortVersionString: 0.3.2
CFBundleVersion: 5
UIDeviceFamily: iPhone + iPad
ITSAppUsesNonExemptEncryption: false
```

The local archive should be signed or re-signed with the personal Apple Developer account during Xcode Organizer distribution. If upload fails, confirm that `com.blkero.prompter` exists as an App ID in Certificates, Identifiers & Profiles and that the App Store Connect app record uses the same Bundle ID.

Current known upload blocker:

```text
Team "<Personal Team>" is not enrolled in the Apple Developer Program.
```

This is expected for a free Personal Team. Resume TestFlight preparation after paid enrollment is complete.

## Official References Checked

- https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview
- https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-external-testers
- https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds

## Suggested TestFlight Release Notes

```text
BLKero Prompter 0.3.2 (5)

本次为个人开发者小范围 TestFlight 外部测试版本：
- 支持 iPhone / iPad 横屏使用
- iPhone 使用全屏提词布局
- iPad 保留文稿编辑 + 提词分栏布局
- 支持播放、暂停、重置、倒计时和双击开始/暂停
- 支持中心进度线手动寻句
- 支持字号、速度、行距、宽度、焦点位置、镜像和语音跟随开关记忆

注意：当前语音跟随仍为模拟引擎，真实麦克风识别和小模型尚未接入。
```

## Go / No-Go Criteria

Go for external TestFlight when:

- Archive succeeds without signing errors.
- Build appears in App Store Connect TestFlight.
- At least one iPhone and one iPad can install the build from TestFlight.
- Landscape lock, playback, editor entry, settings persistence, and reset all pass smoke testing.

No-Go if:

- The app cannot launch from TestFlight.
- Landscape orientation fails on iPhone.
- Controls overlap the teleprompter content in normal iPhone landscape use.
- Settings do not persist after app relaunch.
