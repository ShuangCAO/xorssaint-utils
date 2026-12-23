// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox
import SwiftUI

/// The paragraph calculator ported from TextCal (随算 / InkCalc): a floating,
/// resizable window where every paragraph of free text shows its computed
/// result in a side column. Summoned from the panel's utilities tile or a
/// global shortcut; pinned, it stays above other apps, otherwise it steps
/// aside when the keyboard focus leaves it. The document and every editor
/// choice persist on their own.
final class TextCalculatorService: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = TextCalculatorService()

    @Published private(set) var shortcutRegistrationFailed = false
    @Published private(set) var isPinned = false

    private let hotkey = QuickToolHotkey(id: 25)
    private var panel: NSPanel?
    private var keyMonitor: Any?

    private override init() {
        super.init()
        hotkey.onPress = { [weak self] in self?.toggle() }
    }

    func syncWithPreferences() {
        let available = AppFeature.textCalculator.isAvailable
        let enabled = available
            && UserDefaults.standard.bool(forKey: DefaultsKey.textCalculatorShortcutEnabled)
        let shortcut = GlobalShortcut.saved(for: DefaultsKey.textCalculatorShortcut,
                                            fallback: .textCalculatorDefault)
        shortcutRegistrationFailed = !hotkey.sync(enabled: enabled, shortcut: shortcut,
                                                  storageKey: DefaultsKey.textCalculatorShortcut)
        if !available {
            hide()
            // Uninstalled in the hub: nothing stays resident.
            panel = nil
        }
    }

    func suspend() {
        hotkey.unregister()
        hide()
    }

    var isVisible: Bool {
        panel?.isVisible == true
    }

    func toggle() {
        if isVisible, panel?.isKeyWindow == true {
            hide()
        } else {
            show()
        }
    }

    /// The pin button in the calculator's footer bar calls this.
    func togglePinned() {
        isPinned.toggle()
    }

    func show() {
        guard AppFeature.textCalculator.isAvailable else { return }
        let panel = ensurePanel()
        installKeyMonitor()
        panel.makeKeyAndOrderFront(nil)
        TextCalculatorEditorState.shared.isPasting = false
    }

    func hide() {
        panel?.orderOut(nil)
        isPinned = false
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    // MARK: - Window

    /// Borderless panels refuse key status by default; the editor needs it so
    /// typing works without activating the app.
    private final class KeyableTextCalculatorPanel: OverlayPanel {
        override var canBecomeKey: Bool { true }
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let panel = KeyableTextCalculatorPanel(contentRect: NSRect(origin: .zero,
                                                                   size: TextCalculatorPanelSize.default),
                                               styleMask: [.borderless, .nonactivatingPanel, .resizable],
                                               backing: .buffered,
                                               defer: false)
        panel.title = "Xorssaint"
        panel.isReleasedWhenClosed = false
        // Dragging inside the editor must select text, never move the window.
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.minSize = TextCalculatorPanelSize.min
        panel.delegate = self
        let host = NSHostingController(rootView: TextCalculatorView())
        // No preferred-size tracking: the calculator is user-resizable and the
        // view fills whatever frame the panel has.
        host.sizingOptions = []
        panel.contentViewController = host
        // Assigning the content controller shrinks the window to the view's
        // minimum; restore the remembered (or default) size.
        let size = TextCalculatorPanelSize.saved() ?? TextCalculatorPanelSize.default
        panel.setContentSize(size)
        center(panel)
        self.panel = panel
        return panel
    }

    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        NSSize(width: max(TextCalculatorPanelSize.min.width, frameSize.width),
               height: max(TextCalculatorPanelSize.min.height, frameSize.height))
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        guard let panel else { return }
        TextCalculatorPanelSize.save(panel.contentRect(forFrameRect: panel.frame).size)
    }

    func windowDidResignKey(_ notification: Notification) {
        guard !isPinned,
              notification.object as? NSPanel === panel, panel?.isVisible == true
        else { return }
        hide()
    }

    private func center(_ panel: NSPanel) {
        let size = panel.frame.size
        let screen = NSScreen.pointerVisibleFrame
        let x = screen.midX - size.width / 2
        let y = screen.minY + (screen.height - size.height) * 0.58
        panel.setFrame(NSRect(x: max(screen.minX + 16, min(x, screen.maxX - size.width - 16)),
                              y: max(screen.minY + 16, min(y, screen.maxY - size.height - 16)),
                              width: size.width,
                              height: size.height),
                       display: true,
                       animate: false)
    }

    // MARK: - Local keys

    /// While the calculator is on screen: Esc closes it, and ⌘=/⌘- adjust the
    /// font size. The app's own main menu owns the editing keys.
    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel = self.panel, panel.isVisible, panel.isKeyWindow else {
                return event
            }
            let flags = event.modifierFlags
                .intersection(.deviceIndependentFlagsMask)
                .subtracting([.capsLock, .numericPad])
            if event.keyCode == UInt16(kVK_Escape), flags.isEmpty {
                self.hide()
                return nil
            }
            guard flags.contains(.command) else { return event }
            // "=" matches both ⌘= and ⇧⌘= (the + key is shifted =)
            if event.charactersIgnoringModifiers == "=" {
                TextCalculatorEditorSettings.shared.increaseFontSize()
                return nil
            }
            if event.charactersIgnoringModifiers == "-" {
                TextCalculatorEditorSettings.shared.decreaseFontSize()
                return nil
            }
            return event
        }
    }
}
