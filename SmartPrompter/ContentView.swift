import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var viewModel = TeleprompterViewModel()
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var isEditorPresented = false
    private let appVersion = AppVersion.current

    var body: some View {
        if UIDevice.current.userInterfaceIdiom == .phone {
            phoneLayout
        } else {
            padLayout
        }
    }

    private var padLayout: some View {
        NavigationSplitView {
            ScriptEditorView(viewModel: viewModel, appVersion: appVersion)
                .navigationTitle("文稿")
        } detail: {
            ZStack(alignment: .bottom) {
                TeleprompterView(viewModel: viewModel)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        viewModel.togglePlayback()
                    }

                if !viewModel.isImmersive {
                    ControlPanelView(viewModel: viewModel)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .background(Color.black)
            .animation(.easeInOut(duration: 0.22), value: viewModel.isImmersive)
        }
    }

    private var phoneLayout: some View {
        ZStack(alignment: .bottom) {
            TeleprompterView(viewModel: viewModel)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    viewModel.togglePlayback()
                }
                .ignoresSafeArea()

            if !viewModel.isImmersive {
                VStack(spacing: 0) {
                    phoneTopBar
                    Spacer(minLength: 0)
                    ControlPanelView(viewModel: viewModel)
                }
                .transition(.opacity)
            }
        }
        .background(Color.black)
        .animation(.easeInOut(duration: 0.22), value: viewModel.isImmersive)
        .fullScreenCover(isPresented: $isEditorPresented) {
            NavigationStack {
                ScriptEditorView(viewModel: viewModel, appVersion: appVersion) {
                    isEditorPresented = false
                }
                    .navigationTitle("文稿")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("完成") {
                                isEditorPresented = false
                            }
                        }
                    }
            }
        }
    }

    private var phoneTopBar: some View {
        HStack(spacing: 10) {
            Button {
                isEditorPresented = true
            } label: {
                Label("编辑", systemImage: "square.and.pencil")
            }
            .buttonStyle(.borderedProminent)
            .tint(.yellow)
            .foregroundStyle(.black)

            Button {
                viewModel.resetToStart()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .frame(width: 36, height: 34)
            }
            .buttonStyle(.bordered)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 1) {
                Text(viewModel.trackerStatus)
                    .font(.subheadline.weight(.semibold))
                Text("\(viewModel.documents.count) 篇 · \(viewModel.segments.count) 句 · v\(appVersion.short)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }
}

private struct ScriptEditorView: View {
    @ObservedObject var viewModel: TeleprompterViewModel
    let appVersion: AppVersion
    var onDone: (() -> Void)?

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @FocusState private var isScriptFocused: Bool
    @State private var isDocumentManagerVisible = false

    var body: some View {
        Group {
            if verticalSizeClass == .compact {
                compactEditorLayout
            } else {
                regularEditorLayout
            }
        }
        .padding(verticalSizeClass == .compact ? 8 : 14)
        .background(Color(uiColor: .systemBackground))
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Button("粘贴") {
                    pasteClipboardText()
                }
                Button("清空") {
                    clearScript()
                }
                Spacer()
                Button("收起键盘") {
                    isScriptFocused = false
                }
            }
        }
    }

    private var compactEditorLayout: some View {
        VStack(spacing: 8) {
            compactEditorHeader

            if isDocumentManagerVisible {
                documentList
            } else {
                scriptTextEditor
            }
        }
    }

    private var regularEditorLayout: some View {
        VStack(spacing: 10) {
            editorHeader
            shootingStatsStrip
            documentList
                .frame(height: 176)
            scriptTextEditor
            footer
        }
    }

    private var editorHeader: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.activeDocument?.title ?? "文稿")
                    .font(.headline)
                    .lineLimit(1)
                Text("\(viewModel.documents.count)/\(ScriptDocumentStore.maximumDocumentCount) 篇 · \(viewModel.segments.count) 句")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            editorActionButtons

            Button {
                createDocument()
            } label: {
                Label("新建", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .tint(.yellow)
            .foregroundStyle(.black)

            if let onDone {
                Button("完成") {
                    isScriptFocused = false
                    onDone()
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var compactEditorHeader: some View {
        HStack(spacing: 8) {
            documentMenu

            VStack(alignment: .leading, spacing: 1) {
                Text(viewModel.activeDocument?.title ?? "文稿")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(viewModel.documents.count)/\(ScriptDocumentStore.maximumDocumentCount) 篇 · \(viewModel.segments.count) 句")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            if isDocumentManagerVisible {
                Button {
                    createDocument()
                } label: {
                    Label("新建", systemImage: "plus")
                }
                .buttonStyle(.bordered)
                .font(.caption)
            } else {
                compactEditorActionButtons
            }

            Button {
                isScriptFocused = false
                isDocumentManagerVisible.toggle()
            } label: {
                Label(isDocumentManagerVisible ? "编辑" : "管理", systemImage: isDocumentManagerVisible ? "text.alignleft" : "folder")
            }
            .buttonStyle(.bordered)
            .font(.caption)

            if let onDone {
                Button("完成") {
                    isScriptFocused = false
                    onDone()
                }
                .buttonStyle(.bordered)
                .font(.caption)
            }
        }
    }

    private var shootingStatsStrip: some View {
        HStack(spacing: 8) {
            statPill(title: "\(viewModel.script.count) 字", systemImage: "number")
            statPill(title: "\(viewModel.segments.count) 句", systemImage: "text.quote")
            statPill(title: "\(Int(viewModel.progressFraction * 100))%", systemImage: "chart.line.uptrend.xyaxis")
            statPill(title: viewModel.settings.voiceFollowEnabled ? "语音跟随" : "匀速", systemImage: "waveform")
            Spacer(minLength: 0)
        }
    }

    private func statPill(title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(uiColor: .secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var documentMenu: some View {
        Menu {
            Button {
                createDocument()
            } label: {
                Label("新建文稿", systemImage: "plus")
            }

            Divider()

            ForEach(viewModel.documents) { document in
                Button {
                    isScriptFocused = false
                    viewModel.selectDocument(document)
                } label: {
                    Label(document.title, systemImage: document.id == viewModel.activeDocumentID ? "checkmark.circle.fill" : "doc.text")
                }
            }
        } label: {
            Label("文稿", systemImage: "doc.text")
        }
        .buttonStyle(.bordered)
        .font(.caption)
    }

    private var editorActionButtons: some View {
        HStack(spacing: 8) {
            Button {
                pasteClipboardText()
            } label: {
                Label("粘贴", systemImage: "doc.on.clipboard")
            }
            .buttonStyle(.bordered)

            Button {
                clearScript()
            } label: {
                Label("清空", systemImage: "trash")
            }
            .buttonStyle(.bordered)
            .foregroundStyle(.red)
        }
        .font(.caption)
    }

    private var compactEditorActionButtons: some View {
        HStack(spacing: 6) {
            Button {
                pasteClipboardText()
            } label: {
                Label("粘贴", systemImage: "doc.on.clipboard")
            }
            .buttonStyle(.bordered)

            Button {
                clearScript()
            } label: {
                Label("清空", systemImage: "trash")
            }
            .buttonStyle(.bordered)
            .foregroundStyle(.red)
        }
        .font(.caption2)
    }

    private var documentList: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("文稿库", systemImage: "doc.text")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }

            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(viewModel.documents) { document in
                        documentRow(document)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(10)
        .background(Color(uiColor: .secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func documentRow(_ document: ScriptDocument) -> some View {
        HStack(spacing: 8) {
            Button {
                isScriptFocused = false
                isDocumentManagerVisible = false
                viewModel.selectDocument(document)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: document.id == viewModel.activeDocumentID ? "doc.text.fill" : "doc.text")
                        .foregroundStyle(document.id == viewModel.activeDocumentID ? .yellow : .secondary)
                        .frame(width: 20)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(document.title)
                            .font(.callout.weight(document.id == viewModel.activeDocumentID ? .semibold : .regular))
                            .lineLimit(1)
                        Text(document.updatedAt.formatted(date: .numeric, time: .shortened))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            if viewModel.documents.count > 1 {
                Button {
                    isScriptFocused = false
                    viewModel.deleteDocument(document)
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("删除文稿")
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(document.id == viewModel.activeDocumentID ? Color.yellow.opacity(0.16) : Color(uiColor: .systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    private var scriptTextEditor: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Label("正文", systemImage: "text.alignleft")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button {
                    viewModel.resetToStart()
                } label: {
                    Label("重置进度", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)
                .font(.caption)
            }

            TextEditor(text: Binding(
                get: { viewModel.script },
                set: { viewModel.updateScript($0) }
            ))
            .focused($isScriptFocused)
            .font(.system(size: verticalSizeClass == .compact ? 17 : 18, weight: .regular, design: .rounded))
            .scrollContentBackground(.hidden)
            .padding(12)
            .background(Color(uiColor: .secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .scrollDismissesKeyboard(.interactively)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func pasteClipboardText() {
        guard let clipboardText = UIPasteboard.general.string, !clipboardText.isEmpty else { return }

        isDocumentManagerVisible = false
        let separator = viewModel.script.isEmpty || viewModel.script.hasSuffix("\n") ? "" : "\n"
        viewModel.updateScript(viewModel.script + separator + clipboardText)
        isScriptFocused = true
    }

    private func clearScript() {
        isDocumentManagerVisible = false
        viewModel.updateScript("")
        viewModel.resetToStart()
        isScriptFocused = true
    }

    private func createDocument() {
        isScriptFocused = false
        viewModel.createDocument()
        isDocumentManagerVisible = false
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Image(systemName: "play.rectangle.fill")
                .font(.title3)
                .foregroundStyle(.yellow)
            VStack(alignment: .leading, spacing: 2) {
                Text("BLKero Prompter")
                    .font(.headline)
                Text("开发者：BLKero")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("v\(appVersion.short) (\(appVersion.build))")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

private struct AppVersion {
    let short: String
    let build: String

    static var current: AppVersion {
        let info = Bundle.main.infoDictionary
        return AppVersion(
            short: info?["CFBundleShortVersionString"] as? String ?? "0.0.0",
            build: info?["CFBundleVersion"] as? String ?? "0"
        )
    }
}
