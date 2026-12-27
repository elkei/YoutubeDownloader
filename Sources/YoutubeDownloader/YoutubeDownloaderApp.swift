import AppKit
import Combine
import SwiftUI

private final class FloatingMenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var panel: FloatingMenuPanel!
    private let downloadManager = DownloadManager()
    private var cancellables = Set<AnyCancellable>()
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?

    private let panelWidth: CGFloat = 392
    private let panelHeight: CGFloat = 680

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NotificationManager.shared.requestAuthorization()

        setupPanel()
        setupStatusItem()
        observeDownloadProgress()
    }

    func applicationWillTerminate(_ notification: Notification) {
        removeEventMonitors()
        downloadManager.cancelAllDownloads()
    }

    func applicationDidResignActive(_ notification: Notification) {
        if panel.isVisible && !NSApp.modalWindowIsOpen {
            closePanel()
        }
    }

    private func setupPanel() {
        let panel = FloatingMenuPanel(
            contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false

        let rootView = MenuBarContainerView(
            manager: downloadManager,
            onDismiss: { [weak self] in
                self?.closePanel()
            }
        )
        let hostingController = NSHostingController(rootView: rootView)
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentViewController = hostingController
        self.panel = panel
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        updateStatusButton(progress: nil)
        button.action = #selector(togglePanel(_:))
        button.target = self
    }

    private func observeDownloadProgress() {
        downloadManager.$downloads
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.updateStatusButton(progress: self.downloadManager.averageActiveProgress)
            }
            .store(in: &cancellables)
    }

    private func updateStatusButton(progress: Double?) {
        guard let button = statusItem.button else { return }
        if let progress {
            button.image = NSImage(systemSymbolName: "arrow.down.circle.fill", accessibilityDescription: "Downloading")
            button.imagePosition = .imageLeading
            button.title = " \(Int(progress * 100))%"
        } else {
            button.image = NSImage(systemSymbolName: "arrow.down.circle", accessibilityDescription: "YouTube Downloader")
            button.imagePosition = .imageOnly
            button.title = ""
        }
    }

    @objc private func togglePanel(_ sender: Any?) {
        if panel.isVisible {
            closePanel()
        } else {
            openPanel()
        }
    }

    private func openPanel() {
        guard let button = statusItem.button,
              let buttonWindow = button.window else { return }

        downloadManager.checkClipboardIfNeeded()

        let buttonRectInScreen = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screenFrame = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero

        var x = buttonRectInScreen.midX - panelWidth / 2
        let minX = screenFrame.minX + 6
        let maxX = screenFrame.maxX - panelWidth - 6
        x = max(minX, min(x, maxX))

        let topY = buttonRectInScreen.minY - 4
        let y = topY - panelHeight

        panel.setFrame(NSRect(x: x, y: y, width: panelWidth, height: panelHeight), display: true)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        installEventMonitors()
    }

    private func closePanel() {
        panel.orderOut(nil)
        removeEventMonitors()
    }

    private func installEventMonitors() {
        removeEventMonitors()

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.panel.isVisible, !NSApp.modalWindowIsOpen else { return }
                self.closePanel()
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.closePanel()
                return nil
            }
            return event
        }
    }

    private func removeEventMonitors() {
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
            globalClickMonitor = nil
        }
        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }
    }
}

private extension NSApplication {
    var modalWindowIsOpen: Bool {
        modalWindow != nil || windows.contains { $0 is NSOpenPanel || $0 is NSSavePanel }
    }
}

private struct MenuBarContainerView: View {
    @ObservedObject var manager: DownloadManager
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            MenuBarView(manager: manager)
                .background(VisualEffectBackground())
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.75)
                )
                .shadow(color: .black.opacity(0.32), radius: 14, x: 0, y: 8)
                .padding(.horizontal, 16)
                .padding(.top, 2)

            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    onDismiss()
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

@main
struct YoutubeDownloaderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
