import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - Global shortcut

/// A keyboard shortcut that works system-wide, even when Corkboard isn't the
/// active app. Uses the Carbon hot-key API, which needs no special permissions.
final class GlobalHotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let action: () -> Void

    /// - Parameters:
    ///   - keyCode: a virtual key code, e.g. `kVK_Space`.
    ///   - modifiers: Carbon modifier flags, e.g. `controlKey | optionKey`.
    init(keyCode: Int, modifiers: Int, action: @escaping () -> Void) {
        self.action = action

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let hotKey = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { hotKey.action() }
                return OSStatus(noErr)
            },
            1, &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef
        )

        let hotKeyID = EventHotKeyID(signature: OSType(0x434B_4244) /* "CKBD" */, id: 1)
        RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hotKeyID,
                            GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }
}

// MARK: - Floating quick-add bar

/// A panel that can take typing without bringing Corkboard's main window forward.
private final class QuickAddPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Shows a Spotlight-style bar for jotting a task straight into To Do.
final class QuickAddController {
    static let shortcutDescription = "⌃⌥Space"

    private let store: BoardStore
    private var panel: QuickAddPanel?
    private var hotKey: GlobalHotKey?
    private var resignObserver: NSObjectProtocol?

    init(store: BoardStore) {
        self.store = store
        hotKey = GlobalHotKey(keyCode: kVK_Space, modifiers: controlKey | optionKey) { [weak self] in
            self?.toggle()
        }
    }

    func toggle() {
        if panel?.isVisible == true { close() } else { show() }
    }

    func show() {
        let panel = self.panel ?? makePanel()
        self.panel = panel

        // A fresh view each time, so the text is empty and the field has focus.
        let view = QuickAddView(
            symbol: CardStatus.todo.symbol(store.symbolStyle),
            font: store.font(20, scaled: false),
            onSubmit: { [weak self] title in
                self?.store.add(title: title, notes: "", status: .todo)
                self?.close()
            },
            onCancel: { [weak self] in self?.close() }
        )
        let hosting = NSHostingView(rootView: view)
        panel.contentView = hosting
        panel.setContentSize(hosting.fittingSize)

        // Upper third of the screen with the mouse, like Spotlight.
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
            ?? NSScreen.main
        if let visible = screen?.visibleFrame {
            let size = panel.frame.size
            panel.setFrameOrigin(NSPoint(x: visible.midX - size.width / 2,
                                         y: visible.minY + visible.height * 0.68))
        }
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel?.orderOut(nil)
    }

    private func makePanel() -> QuickAddPanel {
        let panel = QuickAddPanel(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 60),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Clicking anywhere else dismisses it.
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in self?.close() }
        return panel
    }
}

private struct QuickAddView: View {
    let symbol: String
    let font: Font
    let onSubmit: (String) -> Void
    let onCancel: () -> Void

    @ViewState private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("Add to To Do…", text: $text)
                .textFieldStyle(.plain)
                .font(font)
                .focused($focused)
                .onSubmit {
                    let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    if title.isEmpty { onCancel() } else { onSubmit(title) }
                }
                .onExitCommand(perform: onCancel)   // Esc
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(width: 560)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.primary.opacity(0.08)))
        .onAppear {
            DispatchQueue.main.async { focused = true }
        }
    }
}
