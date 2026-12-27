import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var downloadManager: DownloadManager?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NotificationManager.shared.requestAuthorization()
    }

    func applicationWillTerminate(_ notification: Notification) {
        Task { @MainActor in
            downloadManager?.cancelAllDownloads()
        }
    }
}

@main
struct YoutubeDownloaderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var manager = DownloadManager()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(manager: manager)
                .onAppear {
                    appDelegate.downloadManager = manager
                }
        } label: {
            menuBarLabel
        }
        .menuBarExtraStyle(.window)
    }

    @ViewBuilder
    private var menuBarLabel: some View {
        if let progress = manager.averageActiveProgress {
            HStack(spacing: 3) {
                Image(systemName: "arrow.down.circle.fill")
                Text("\(Int(progress * 100))%")
                    .monospacedDigit()
            }
        } else {
            Image(systemName: "arrow.down.circle")
        }
    }
}
