import SwiftUI
import AppKit

final class ViewState: ObservableObject {
    @Published var preview: NSImage?
    @Published var text = ""
    @Published var captureLabel = "範囲を選択"
    @Published var status = "「範囲を選択」を押して、文章や数式をドラッグで囲みます。"
    @Published var busy = false
    @Published var error = false
    @Published var permissionNeeded = false
    @Published var loginEnabled = false
    @Published var seconds: Double?
    @Published var mode = RecognitionMode(rawValue: UserDefaults.standard.string(forKey: "mode") ?? "") ?? .mixed {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "mode") }
    }
}

struct ReviewView: View {
    @ObservedObject var state: ViewState
    let capture: () -> Void
    let fromClipboard: () -> Void
    let openFile: () -> Void
    let copy: () -> Void
    let settings: () -> Void
    let toggleLogin: () -> Void
    private let teal = Color(red: 0.01, green: 0.41, blue: 0.42)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 54, height: 54)
                VStack(alignment: .leading, spacing: 3) {
                    Text("TeX Lens").font(.system(size: 24, weight: .semibold, design: .rounded))
                    Text("GLM-OCR  ·  この Mac で認識").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("認識モード", selection: $state.mode) {
                    ForEach(RecognitionMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden().frame(width: 190).disabled(state.busy)
            }
            HStack(spacing: 10) {
                Button(action: capture) { Label(state.captureLabel, systemImage: "viewfinder") }
                    .buttonStyle(.borderedProminent).tint(teal)
                Button(action: fromClipboard) { Label("クリップボードの画像", systemImage: "doc.on.clipboard") }
                Button(action: openFile) { Label("画像を開く…", systemImage: "photo") }
            }.controlSize(.large).disabled(state.busy)
            HStack(spacing: 8) {
                if state.busy { ProgressView().controlSize(.small) }
                else { Image(systemName: state.error ? "exclamationmark.triangle.fill" : "info.circle")
                    .foregroundStyle(state.error ? Color.orange : Color.secondary) }
                Text(state.status).font(.callout).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                Spacer()
                if state.permissionNeeded { Button("画面収録の設定を開く", action: settings) }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .textBackgroundColor))
                if let image = state.preview {
                    Image(nsImage: image).resizable().scaledToFit().padding(10)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "text.viewfinder").font(.system(size: 38))
                        Text("選択した範囲がここに表示されます。")
                        Text("Esc で範囲選択をキャンセルできます。").font(.callout)
                    }.foregroundStyle(.secondary)
                }
            }.frame(minHeight: 120, idealHeight: 175, maxHeight: 230)
            HStack {
                Text("認識結果").font(.headline)
                if let seconds = state.seconds {
                    Text(String(format: "%.1f 秒", seconds)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Spacer()
                Text("ここで修正してから再コピーできます。").font(.callout).foregroundStyle(.secondary)
            }
            TextEditor(text: $state.text)
                .font(.system(size: 15, design: .monospaced))
                .scrollContentBackground(.hidden).padding(10)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                .disabled(state.busy).frame(minHeight: 120, maxHeight: .infinity)
            HStack {
                Toggle("ログイン時に起動", isOn: Binding(get: { state.loginEnabled }, set: { _ in toggleLogin() }))
                    .toggleStyle(.checkbox).font(.callout)
                Spacer()
                Button(action: copy) { Label("コピー", systemImage: "doc.on.doc").padding(.horizontal, 12) }
                    .controlSize(.large).buttonStyle(.borderedProminent).tint(teal)
                    .disabled(state.busy || state.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.padding(22).frame(minWidth: 610, minHeight: 550)
    }
}

@MainActor
final class Feedback {
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?

    func show(_ message: String, symbol: String, persistent: Bool = false) {
        hide()
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let label = NSHostingView(rootView: Label(message, systemImage: symbol)
            .font(.system(size: 14, weight: .medium)).foregroundStyle(.white)
            .padding(.horizontal, 20).padding(.vertical, 12)
            .background(Color.black.opacity(0.84), in: Capsule()).fixedSize())
        let size = label.fittingSize
        let frame = NSRect(x: screen.visibleFrame.midX - size.width/2, y: screen.visibleFrame.minY + 50,
                           width: size.width, height: size.height)
        let hud = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        hud.isOpaque = false
        hud.backgroundColor = .clear
        hud.hidesOnDeactivate = false
        hud.ignoresMouseEvents = true
        hud.level = .floating
        hud.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hud.contentView = label
        hud.orderFrontRegardless()
        panel = hud
        if !persistent {
            let delayed = DispatchWorkItem { [weak self] in self?.hide() }
            hideWork = delayed
            DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: delayed)
        }
    }
    func hide() {
        hideWork?.cancel()
        panel?.orderOut(nil)
        panel = nil
    }
}
