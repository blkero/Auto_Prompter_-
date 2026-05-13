import SwiftUI

struct ControlPanelView: View {
    @ObservedObject var viewModel: TeleprompterViewModel
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        if verticalSizeClass == .compact {
            compactPanel
        } else {
            regularPanel
        }
    }

    private var regularPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    viewModel.togglePlayback()
                } label: {
                    Image(systemName: viewModel.isPlaying || viewModel.countdownRemaining != nil ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .frame(width: 46, height: 42)
                }
                .buttonStyle(.borderedProminent)
                .tint(.yellow)
                .foregroundStyle(.black)

                Button {
                    viewModel.resetToStart()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.bordered)

                status

                Spacer(minLength: 12)

                activeToolbarButton(
                    title: "语音",
                    systemImage: "waveform",
                    isOn: viewModel.settings.voiceFollowEnabled,
                    accessibilityLabel: "语音跟随"
                ) {
                    viewModel.settings.voiceFollowEnabled.toggle()
                }

                activeToolbarButton(
                    title: "停顿",
                    systemImage: "pause.circle",
                    isOn: viewModel.settings.autoPauseOnSilence,
                    accessibilityLabel: "静音暂停"
                ) {
                    viewModel.settings.autoPauseOnSilence.toggle()
                }

                activeToolbarButton(
                    title: "镜像",
                    systemImage: "rectangle.leftthird.inset.filled",
                    isOn: viewModel.settings.mirrorText,
                    accessibilityLabel: "镜像"
                ) {
                    viewModel.settings.mirrorText.toggle()
                }

                Menu {
                    Button("无") { viewModel.settings.countdownSeconds = 0 }
                    Button("3 秒") { viewModel.settings.countdownSeconds = 3 }
                    Button("5 秒") { viewModel.settings.countdownSeconds = 5 }
                    Button("10 秒") { viewModel.settings.countdownSeconds = 10 }
                } label: {
                    Label(countdownTitle, systemImage: "timer")
                        .frame(width: 86)
                }
                .buttonStyle(.bordered)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    controlSlider(
                        title: "字号",
                        systemImage: "textformat.size",
                        value: $viewModel.settings.fontSize,
                        range: 28...76,
                        valueText: "\(Int(viewModel.settings.fontSize))"
                    )

                    controlSlider(
                        title: "速度",
                        systemImage: "speedometer",
                        value: $viewModel.settings.scrollSpeed,
                        range: 0.5...4,
                        valueText: String(format: "%.1f", viewModel.settings.scrollSpeed)
                    )

                    controlSlider(
                        title: "行距",
                        systemImage: "arrow.up.and.down.text.horizontal",
                        value: $viewModel.settings.lineSpacing,
                        range: 8...28,
                        valueText: "\(Int(viewModel.settings.lineSpacing))"
                    )

                    controlSlider(
                        title: "宽度",
                        systemImage: "arrow.left.and.right",
                        value: $viewModel.settings.contentWidthRatio,
                        range: 0.48...0.92,
                        valueText: "\(Int(viewModel.settings.contentWidthRatio * 100))%"
                    )

                    controlSlider(
                        title: "焦点",
                        systemImage: "scope",
                        value: $viewModel.settings.focusPosition,
                        range: 0.38...0.62,
                        valueText: "\(Int(viewModel.settings.focusPosition * 100))%"
                    )
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 24)
        .padding(.bottom, 18)
    }

    private var compactPanel: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    viewModel.togglePlayback()
                } label: {
                    Image(systemName: viewModel.isPlaying || viewModel.countdownRemaining != nil ? "pause.fill" : "play.fill")
                        .font(.headline)
                        .frame(width: 42, height: 36)
                }
                .buttonStyle(.borderedProminent)
                .tint(.yellow)
                .foregroundStyle(.black)

                status
                    .frame(maxWidth: .infinity, alignment: .leading)

                compactToggle(
                    systemImage: "waveform",
                    isOn: viewModel.settings.voiceFollowEnabled,
                    accessibilityLabel: "语音跟随"
                ) {
                    viewModel.settings.voiceFollowEnabled.toggle()
                }

                compactToggle(
                    systemImage: "pause.circle",
                    isOn: viewModel.settings.autoPauseOnSilence,
                    accessibilityLabel: "静音暂停"
                ) {
                    viewModel.settings.autoPauseOnSilence.toggle()
                }

                compactToggle(
                    systemImage: "rectangle.leftthird.inset.filled",
                    isOn: viewModel.settings.mirrorText,
                    accessibilityLabel: "镜像"
                ) {
                    viewModel.settings.mirrorText.toggle()
                }

                Menu {
                    Button("无") { viewModel.settings.countdownSeconds = 0 }
                    Button("3 秒") { viewModel.settings.countdownSeconds = 3 }
                    Button("5 秒") { viewModel.settings.countdownSeconds = 5 }
                    Button("10 秒") { viewModel.settings.countdownSeconds = 10 }
                } label: {
                    Image(systemName: "timer")
                        .frame(width: 36, height: 34)
                        .overlay(alignment: .bottomTrailing) {
                            if viewModel.settings.countdownSeconds > 0 {
                                Text("\(viewModel.settings.countdownSeconds)")
                                    .font(.caption2.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(.yellow)
                                    .offset(x: 4, y: 3)
                            }
                        }
                }
                .buttonStyle(.bordered)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    compactSlider(
                        title: "字号",
                        systemImage: "textformat.size",
                        value: $viewModel.settings.fontSize,
                        range: 24...64,
                        valueText: "\(Int(viewModel.settings.fontSize))"
                    )

                    compactSlider(
                        title: "速度",
                        systemImage: "speedometer",
                        value: $viewModel.settings.scrollSpeed,
                        range: 0.5...4,
                        valueText: String(format: "%.1f", viewModel.settings.scrollSpeed)
                    )

                    compactSlider(
                        title: "行距",
                        systemImage: "arrow.up.and.down.text.horizontal",
                        value: $viewModel.settings.lineSpacing,
                        range: 6...24,
                        valueText: "\(Int(viewModel.settings.lineSpacing))"
                    )

                    compactSlider(
                        title: "宽度",
                        systemImage: "arrow.left.and.right",
                        value: $viewModel.settings.contentWidthRatio,
                        range: 0.5...0.95,
                        valueText: "\(Int(viewModel.settings.contentWidthRatio * 100))%"
                    )

                    compactSlider(
                        title: "焦点",
                        systemImage: "scope",
                        value: $viewModel.settings.focusPosition,
                        range: 0.36...0.64,
                        valueText: "\(Int(viewModel.settings.focusPosition * 100))%"
                    )
                }
                .padding(.horizontal, 2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(viewModel.trackerStatus)
                    .font(.headline)
                Text("\(Int(viewModel.progressFraction * 100))%")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.yellow)
            }
            ProgressView(value: viewModel.progressFraction)
                .tint(.yellow)
                .frame(height: 4)
            Text(viewModel.lastTranscript.isEmpty ? "等待开始 · 剩余 \(viewModel.remainingCharacterCount) 字" : String(viewModel.lastTranscript.suffix(18)))
                .font(.caption)
                .lineLimit(1)
                .foregroundStyle(.secondary)
        }
        .frame(width: verticalSizeClass == .compact ? 190 : 240, alignment: .leading)
    }

    private var countdownTitle: String {
        viewModel.settings.countdownSeconds == 0 ? "倒计时" : "\(viewModel.settings.countdownSeconds)秒"
    }

    private func controlSlider(
        title: String,
        systemImage: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        valueText: String
    ) -> some View {
        HStack(spacing: 8) {
            Label(title, systemImage: systemImage)
                .frame(width: 72, alignment: .leading)
            Slider(value: value, in: range)
                .frame(width: 150)
            Text(valueText)
                .monospacedDigit()
                .frame(width: 42, alignment: .trailing)
        }
        .font(.callout)
    }

    private func compactToggle(
        systemImage: String,
        isOn: Bool,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .frame(width: 36, height: 34)
                .foregroundStyle(isOn ? .yellow : .primary)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(accessibilityLabel)
    }

    private func activeToolbarButton(
        title: String,
        systemImage: String,
        isOn: Bool,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.callout.weight(.semibold))
                .frame(width: 70)
                .foregroundStyle(isOn ? .black : .primary)
        }
        .buttonStyle(.borderedProminent)
        .tint(isOn ? .yellow : .gray.opacity(0.24))
        .accessibilityLabel(accessibilityLabel)
    }

    private func compactSlider(
        title: String,
        systemImage: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        valueText: String
    ) -> some View {
        HStack(spacing: 7) {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .frame(width: 22)
            Slider(value: value, in: range)
                .frame(width: 118)
            Text(valueText)
                .monospacedDigit()
                .frame(width: 38, alignment: .trailing)
        }
        .font(.caption)
    }
}
