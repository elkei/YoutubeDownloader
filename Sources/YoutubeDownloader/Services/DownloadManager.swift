import AppKit
import Foundation
import SwiftUI

@MainActor
final class DownloadManager: ObservableObject {
    @Published var urlInput: String = ""
    @Published var selectedFormat: DownloadFormat = .mp4
    @Published var selectedQuality: VideoQuality = .best
    @Published var downloads: [DownloadItem] = []
    @Published var downloadDirectory: URL
    @Published var autoPasteClipboard: Bool {
        didSet {
            UserDefaults.standard.set(autoPasteClipboard, forKey: Keys.autoPasteClipboard)
        }
    }
    @Published var ytDlpPath: URL?
    @Published var ffmpegPath: URL?
    @Published var jsRuntimePath: URL?
    @Published var jsRuntimeName: String?
    @Published var ytDlpVersion: String?
    @Published var isUpdatingEngine: Bool = false
    @Published var engineStatusMessage: String?
    @Published var inputError: String?
    @Published var showSettings: Bool = false
    @Published var settingsSectionHeight: CGFloat = 158

    private var activeProcesses: [UUID: Process] = [:]
    private var cancelledIDs: Set<UUID> = []
    private var lastAutoFilledClipboard: String?

    private enum Keys {
        static let downloadDirectory = "downloadDirectoryPath"
        static let autoPasteClipboard = "autoPasteClipboard"
    }

    init() {
        if let savedPath = UserDefaults.standard.string(forKey: Keys.downloadDirectory),
           FileManager.default.fileExists(atPath: savedPath) {
            self.downloadDirectory = URL(fileURLWithPath: savedPath, isDirectory: true)
        } else {
            self.downloadDirectory = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads", isDirectory: true)
        }

        if UserDefaults.standard.object(forKey: Keys.autoPasteClipboard) == nil {
            self.autoPasteClipboard = true
        } else {
            self.autoPasteClipboard = UserDefaults.standard.bool(forKey: Keys.autoPasteClipboard)
        }

        refreshBinaries()
    }

    var activeDownloadCount: Int {
        downloads.filter { $0.status.isActive }.count
    }

    var averageActiveProgress: Double? {
        let active = downloads.filter { $0.status.isActive }
        guard !active.isEmpty else { return nil }
        let sum = active.reduce(0.0) { $0 + $1.progress }
        return sum / Double(active.count)
    }

    func refreshBinaries() {
        ytDlpPath = BinaryLocator.locate("yt-dlp")
        ffmpegPath = BinaryLocator.locate("ffmpeg")
        if let deno = BinaryLocator.locate("deno") {
            jsRuntimePath = deno
            jsRuntimeName = "deno"
        } else if let node = BinaryLocator.locate("node") {
            jsRuntimePath = node
            jsRuntimeName = "node"
        } else {
            jsRuntimePath = nil
            jsRuntimeName = nil
        }

        if let ytDlp = ytDlpPath {
            Task {
                let version = await BinaryLocator.fetchVersion(of: ytDlp)
                await MainActor.run {
                    self.ytDlpVersion = version
                }
            }
        } else {
            ytDlpVersion = nil
        }
    }

    func updateYtDlpEngine() {
        guard !isUpdatingEngine else { return }
        isUpdatingEngine = true
        engineStatusMessage = "최신 yt-dlp 다운로드 중..."

        Task {
            do {
                let newURL = try await BinaryLocator.updateYtDlp()
                let version = await BinaryLocator.fetchVersion(of: newURL)
                await MainActor.run {
                    self.ytDlpPath = newURL
                    self.ytDlpVersion = version
                    self.isUpdatingEngine = false
                    self.engineStatusMessage = "업데이트 완료 (\(version ?? "최신"))"
                }
            } catch {
                await MainActor.run {
                    self.isUpdatingEngine = false
                    self.engineStatusMessage = "업데이트 실패: \(error.localizedDescription)"
                }
            }
        }
    }

    func checkClipboardIfNeeded(force: Bool = false) {
        guard force || autoPasteClipboard else { return }
        guard let raw = NSPasteboard.general.string(forType: .string)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !raw.isEmpty,
            isValidYouTubeURL(raw) else {
            return
        }

        if force || urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || raw != lastAutoFilledClipboard {
            if force || urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                urlInput = raw
                lastAutoFilledClipboard = raw
                inputError = nil
            }
        }
    }

    func isValidYouTubeURL(_ string: String) -> Bool {
        guard let url = URL(string: string),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host?.lowercased() else {
            return false
        }

        let allowedHosts = [
            "youtube.com",
            "www.youtube.com",
            "m.youtube.com",
            "music.youtube.com",
            "youtu.be",
            "www.youtu.be"
        ]
        return allowedHosts.contains(host)
    }

    func chooseDownloadDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.directoryURL = downloadDirectory
        panel.prompt = "저장 폴더 선택"

        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let selected = panel.url {
            downloadDirectory = selected
            UserDefaults.standard.set(selected.path, forKey: Keys.downloadDirectory)
        }
    }

    func openDownloadDirectory() {
        NSWorkspace.shared.open(downloadDirectory)
    }

    func revealInFinder(item: DownloadItem) {
        if let path = item.outputPath, FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            openDownloadDirectory()
        }
    }

    func startDownload() {
        let trimmed = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            inputError = "유튜브 주소를 입력해 주세요."
            return
        }
        guard isValidYouTubeURL(trimmed) else {
            inputError = "올바른 유튜브 주소(youtube.com / youtu.be)가 아닙니다."
            return
        }
        guard let ytDlp = ytDlpPath else {
            inputError = "yt-dlp 엔진이 없습니다. 아래 설정에서 엔진을 설치/업데이트해 주세요."
            return
        }
        if selectedFormat == .mp3 && ffmpegPath == nil {
            inputError = "MP3 변환에는 ffmpeg가 필요합니다."
            return
        }

        inputError = nil
        let item = DownloadItem(
            url: trimmed,
            format: selectedFormat,
            quality: selectedQuality
        )
        downloads.insert(item, at: 0)
        urlInput = ""

        runDownloadProcess(item: item, ytDlp: ytDlp, ffmpeg: ffmpegPath)
    }

    func retryDownload(item: DownloadItem) {
        guard let ytDlp = ytDlpPath else {
            inputError = "yt-dlp 엔진을 찾을 수 없습니다."
            return
        }
        let newItem = DownloadItem(
            url: item.url,
            title: item.title,
            format: item.format,
            quality: item.quality
        )
        downloads.insert(newItem, at: 0)
        runDownloadProcess(item: newItem, ytDlp: ytDlp, ffmpeg: ffmpegPath)
    }

    func cancelDownload(id: UUID) {
        cancelledIDs.insert(id)
        if let process = activeProcesses[id], process.isRunning {
            process.terminate()
        }
        updateItem(id: id) { item in
            item.status = .cancelled
            item.speed = ""
            item.eta = ""
        }
    }

    func cancelAllDownloads() {
        for (id, process) in activeProcesses {
            cancelledIDs.insert(id)
            if process.isRunning {
                process.terminate()
            }
        }
        activeProcesses.removeAll()
    }

    func removeItem(id: UUID) {
        if let process = activeProcesses[id], process.isRunning {
            cancelledIDs.insert(id)
            process.terminate()
        }
        activeProcesses.removeValue(forKey: id)
        downloads.removeAll { $0.id == id }
    }

    func clearFinishedDownloads() {
        downloads.removeAll { !$0.status.isActive }
    }

    private func runDownloadProcess(item: DownloadItem, ytDlp: URL, ffmpeg: URL?) {
        let itemID = item.id
        let process = Process()
        process.executableURL = ytDlp
        process.arguments = buildArguments(for: item, ffmpeg: ffmpeg)

        // Ensure PATH includes Homebrew so yt-dlp can find deno/node/ffmpeg if needed
        var env = ProcessInfo.processInfo.environment
        let existingPath = env["PATH"] ?? "/usr/bin:/bin"
        let extraPaths = [
            BinaryLocator.appSupportBinDirectory.path,
            Bundle.main.resourceURL?.appendingPathComponent("bin").path,
            "/opt/homebrew/bin",
            "/usr/local/bin"
        ].compactMap { $0 }.joined(separator: ":")
        env["PATH"] = "\(extraPaths):\(existingPath)"
        process.environment = env

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let stdoutBuffer = LineBuffer()
        let stderrBuffer = LineBuffer()
        let lastErrorCollector = LastErrorCollector()

        stdoutPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            let lines = stdoutBuffer.append(data)
            guard !lines.isEmpty else { return }
            Task { @MainActor [weak self] in
                for line in lines {
                    self?.handleStdoutLine(line, for: itemID)
                }
            }
        }

        stderrPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            let lines = stderrBuffer.append(data)
            for line in lines {
                let cleaned = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if cleaned.hasPrefix("ERROR:") {
                    lastErrorCollector.set(cleaned.replacingOccurrences(of: "ERROR:", with: "").trimmingCharacters(in: .whitespaces))
                }
            }
        }

        process.terminationHandler = { [weak self] proc in
            stdoutPipe.fileHandleForReading.readabilityHandler = nil
            stderrPipe.fileHandleForReading.readabilityHandler = nil

            let remainingStdout = stdoutBuffer.flush()
            let remainingStderr = stderrBuffer.flush()
            for line in remainingStderr {
                let cleaned = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if cleaned.hasPrefix("ERROR:") {
                    lastErrorCollector.set(cleaned.replacingOccurrences(of: "ERROR:", with: "").trimmingCharacters(in: .whitespaces))
                }
            }

            Task { @MainActor [weak self] in
                guard let self else { return }
                for line in remainingStdout {
                    self.handleStdoutLine(line, for: itemID)
                }

                self.activeProcesses.removeValue(forKey: itemID)

                if self.cancelledIDs.remove(itemID) != nil {
                    self.updateItem(id: itemID) { $0.status = .cancelled }
                    return
                }

                if proc.terminationStatus == 0 {
                    var completedTitle = "영상"
                    var completedFormat = item.format
                    self.updateItem(id: itemID) { target in
                        target.progress = 1.0
                        target.status = .completed
                        target.speed = ""
                        target.eta = ""
                        completedTitle = target.title
                        completedFormat = target.format
                    }
                    NotificationManager.shared.notifyCompleted(title: completedTitle, format: completedFormat)
                } else {
                    let message = lastErrorCollector.get() ?? "다운로드 중 오류가 발생했습니다 (코드 \(proc.terminationStatus))."
                    var failedTitle = "영상"
                    self.updateItem(id: itemID) { target in
                        target.status = .failed(message)
                        target.speed = ""
                        target.eta = ""
                        failedTitle = target.title
                    }
                    NotificationManager.shared.notifyFailed(title: failedTitle, reason: message)
                }
            }
        }

        do {
            try process.run()
            activeProcesses[itemID] = process
        } catch {
            updateItem(id: itemID) { target in
                target.status = .failed("실행 오류: \(error.localizedDescription)")
            }
        }
    }

    private func buildArguments(for item: DownloadItem, ffmpeg: URL?) -> [String] {
        var args: [String] = [
            "--newline",
            "--no-playlist",
            "--no-simulate",
            "--progress-template", "download:YTDL_PROG|%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s",
            "--print", "before_dl:YTDL_TITLE|%(title)s",
            "--print", "after_move:YTDL_FILE|%(filepath)s",
            "-o", downloadDirectory.appendingPathComponent("%(title).120B [%(id)s].%(ext)s").path
        ]

        if let ffmpeg {
            args.append(contentsOf: ["--ffmpeg-location", ffmpeg.deletingLastPathComponent().path])
        }

        if let jsName = jsRuntimeName, let jsPath = jsRuntimePath {
            args.append(contentsOf: ["--js-runtimes", "\(jsName):\(jsPath.path)"])
        }

        switch item.format {
        case .mp3:
            args.append(contentsOf: [
                "-x",
                "--audio-format", "mp3",
                "--audio-quality", "0"
            ])
        case .mp4:
            if ffmpeg != nil {
                switch item.quality {
                case .best:
                    args.append(contentsOf: [
                        "-f", "bestvideo[ext=mp4]+bestaudio[ext=m4a]/bestvideo+bestaudio/best",
                        "--merge-output-format", "mp4"
                    ])
                case .p1080:
                    args.append(contentsOf: [
                        "-f", "bestvideo[height<=1080][ext=mp4]+bestaudio[ext=m4a]/bestvideo[height<=1080]+bestaudio/best[height<=1080]/best",
                        "--merge-output-format", "mp4"
                    ])
                case .p720:
                    args.append(contentsOf: [
                        "-f", "bestvideo[height<=720][ext=mp4]+bestaudio[ext=m4a]/bestvideo[height<=720]+bestaudio/best[height<=720]/best",
                        "--merge-output-format", "mp4"
                    ])
                }
            } else {
                switch item.quality {
                case .best:
                    args.append(contentsOf: ["-f", "best[ext=mp4]/best"])
                case .p1080:
                    args.append(contentsOf: ["-f", "best[height<=1080][ext=mp4]/best[height<=1080]/best"])
                case .p720:
                    args.append(contentsOf: ["-f", "best[height<=720][ext=mp4]/best[height<=720]/best"])
                }
            }
        }

        args.append(item.url)
        return args
    }

    private func handleStdoutLine(_ rawLine: String, for itemID: UUID) {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return }

        if line.hasPrefix("YTDL_TITLE|") {
            let title = String(line.dropFirst("YTDL_TITLE|".count))
            if !title.isEmpty {
                updateItem(id: itemID) { $0.title = title }
            }
        } else if line.hasPrefix("YTDL_PROG|") {
            let parts = line.components(separatedBy: "|")
            if parts.count >= 4 {
                let percentText = parts[1]
                    .replacingOccurrences(of: "%", with: "")
                    .trimmingCharacters(in: .whitespaces)
                let speedText = parts[2].trimmingCharacters(in: .whitespaces)
                let etaText = parts[3].trimmingCharacters(in: .whitespaces)

                updateItem(id: itemID) { item in
                    if let percent = Double(percentText) {
                        item.progress = max(0, min(1, percent / 100.0))
                    }
                    item.speed = speedText == "Unknown B/s" || speedText == "NA" ? "" : speedText
                    item.eta = etaText == "Unknown" || etaText == "NA" ? "" : etaText
                    if item.status == .preparing || item.status == .downloading {
                        item.status = .downloading
                    }
                }
            }
        } else if line.hasPrefix("YTDL_FILE|") {
            let path = String(line.dropFirst("YTDL_FILE|".count))
            if !path.isEmpty {
                updateItem(id: itemID) { $0.outputPath = path }
            }
        } else if line.contains("[Merger]") || line.contains("[ExtractAudio]") || line.contains("[VideoRemuxer]") {
            updateItem(id: itemID) { item in
                item.status = .converting
                item.progress = 0.99
            }
        }
    }

    private func updateItem(id: UUID, transform: (inout DownloadItem) -> Void) {
        guard let index = downloads.firstIndex(where: { $0.id == id }) else { return }
        transform(&downloads[index])
    }
}

private final class LineBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()

    func append(_ data: Data) -> [String] {
        lock.lock()
        defer { lock.unlock() }
        buffer.append(data)

        var lines: [String] = []
        let newline = Data([0x0A])
        while let range = buffer.range(of: newline) {
            let lineData = buffer.subdata(in: 0..<range.lowerBound)
            buffer.removeSubrange(0..<range.upperBound)
            if let str = String(data: lineData, encoding: .utf8) {
                lines.append(str)
            }
        }
        return lines
    }

    func flush() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        guard !buffer.isEmpty else { return [] }
        let remaining = buffer
        buffer = Data()
        if let str = String(data: remaining, encoding: .utf8) {
            return [str]
        }
        return []
    }
}

private final class LastErrorCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var message: String?

    func set(_ value: String) {
        lock.lock()
        message = value
        lock.unlock()
    }

    func get() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return message
    }
}
