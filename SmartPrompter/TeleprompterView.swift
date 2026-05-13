import SwiftUI

struct TeleprompterView: View {
    @ObservedObject var viewModel: TeleprompterViewModel
    @State private var isManualSeeking = false

    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                let progressLineY = geometry.size.height * viewModel.settings.focusPosition

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: viewModel.settings.lineSpacing) {
                        ForEach(viewModel.segments) { segment in
                            Text(segment.text)
                                .font(.system(size: viewModel.settings.fontSize, weight: fontWeight(for: segment), design: .rounded))
                                .lineSpacing(viewModel.settings.lineSpacing)
                                .foregroundStyle(color(for: segment))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(segment.id)
                                .background {
                                    GeometryReader { segmentGeometry in
                                        Color.clear.preference(
                                            key: SegmentFramePreferenceKey.self,
                                            value: [
                                                SegmentFrame(
                                                    id: segment.id,
                                                    frame: segmentGeometry.frame(in: .named("teleprompterScroll"))
                                                )
                                            ]
                                        )
                                    }
                                }
                                .animation(.easeInOut(duration: 0.18), value: viewModel.activeSegmentID)
                        }
                    }
                    .frame(width: max(360, geometry.size.width * viewModel.settings.contentWidthRatio), alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.top, geometry.size.height * 0.46)
                    .padding(.bottom, geometry.size.height * 0.52)
                }
                .coordinateSpace(name: "teleprompterScroll")
                .scrollIndicators(.hidden)
                .overlay(alignment: .top) {
                    focusFrame(in: geometry.size)
                        .offset(y: progressLineY - focusFrameHeight / 2)
                }
                .overlay(alignment: .center) {
                    if let remaining = viewModel.countdownRemaining {
                        Text("\(remaining)")
                            .font(.system(size: 112, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.yellow)
                            .shadow(color: .black.opacity(0.45), radius: 18)
                    }
                }
                .scaleEffect(x: viewModel.settings.mirrorText ? -1 : 1, y: 1)
                .onAppear {
                    proxy.scrollTo(viewModel.activeSegmentID, anchor: focusAnchor)
                }
                .onChange(of: viewModel.activeSegmentID) { _, id in
                    if !isManualSeeking {
                        withAnimation(.easeInOut(duration: 0.34)) {
                            proxy.scrollTo(id, anchor: focusAnchor)
                        }
                    }
                }
                .onChange(of: viewModel.settings.focusPosition) { _, _ in
                    withAnimation(.easeInOut(duration: 0.2)) {
                        proxy.scrollTo(viewModel.activeSegmentID, anchor: focusAnchor)
                    }
                }
                .onPreferenceChange(SegmentFramePreferenceKey.self) { frames in
                    guard isManualSeeking, !viewModel.isImmersive else { return }
                    guard let segmentID = nearestSegmentID(to: progressLineY, in: frames) else { return }
                    viewModel.seek(toSegmentID: segmentID)
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { _ in
                            if !viewModel.isImmersive {
                                isManualSeeking = true
                            }
                        }
                        .onEnded { _ in
                            guard isManualSeeking else { return }
                            isManualSeeking = false
                            withAnimation(.easeInOut(duration: 0.22)) {
                                proxy.scrollTo(viewModel.activeSegmentID, anchor: focusAnchor)
                            }
                        }
                )
            }
        }
    }

    private var focusAnchor: UnitPoint {
        UnitPoint(x: 0.5, y: viewModel.settings.focusPosition)
    }

    private var focusFrameHeight: CGFloat {
        min(max(viewModel.settings.fontSize * 2.18 + viewModel.settings.lineSpacing * 1.4, 96), 172)
    }

    private func focusFrame(in size: CGSize) -> some View {
        let frameWidth = max(360, size.width * viewModel.settings.contentWidthRatio)

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 2)
                .stroke(.yellow.opacity(0.92), lineWidth: 1.4)
                .background(.black.opacity(0.04))

            HStack(spacing: 5) {
                Text("智能语音提词")
                Text("\(Int(viewModel.progressFraction * 100))%")
                    .monospacedDigit()
            }
            .font(.system(size: 7, weight: .bold, design: .rounded))
            .foregroundStyle(.yellow)
            .padding(.horizontal, 7)
            .background(.black)
            .offset(x: 12, y: -4)
        }
        .frame(width: frameWidth, height: focusFrameHeight)
        .frame(maxWidth: .infinity)
        .shadow(color: .yellow.opacity(0.22), radius: 8)
        .allowsHitTesting(false)
    }

    private func nearestSegmentID(to progressLineY: CGFloat, in frames: [SegmentFrame]) -> Int? {
        guard !frames.isEmpty else { return nil }

        if let containingFrame = frames.first(where: { $0.frame.minY <= progressLineY && $0.frame.maxY >= progressLineY }) {
            return containingFrame.id
        }

        return frames.min { left, right in
            abs(left.frame.midY - progressLineY) < abs(right.frame.midY - progressLineY)
        }?.id
    }

    private func color(for segment: ScriptSegment) -> Color {
        if segment.id == viewModel.activeSegmentID {
            return .white
        }

        if segment.id < viewModel.activeSegmentID {
            return .white.opacity(0.38)
        }

        return .white.opacity(viewModel.settings.highContrast ? 0.92 : 0.72)
    }

    private func fontWeight(for segment: ScriptSegment) -> Font.Weight {
        segment.id == viewModel.activeSegmentID ? .bold : .semibold
    }
}

private struct SegmentFrame: Equatable {
    let id: Int
    let frame: CGRect
}

private struct SegmentFramePreferenceKey: PreferenceKey {
    static var defaultValue: [SegmentFrame] = []

    static func reduce(value: inout [SegmentFrame], nextValue: () -> [SegmentFrame]) {
        value.append(contentsOf: nextValue())
    }
}
