import Foundation

struct BinaryLocator {
    static var appSupportBinDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return appSupport
            .appendingPathComponent("YoutubeDownloader", isDirectory: true)
            .appendingPathComponent("bin", isDirectory: true)
    }

    static func locate(_ binaryName: String) -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []

        // 1. User-updated binary in Application Support (highest priority)
        candidates.append(appSupportBinDirectory.appendingPathComponent(binaryName))

        // 2. Bundled binary inside .app/Contents/Resources/bin/
        if let resourceURL = Bundle.main.resourceURL {
            candidates.append(
                resourceURL
                    .appendingPathComponent("bin", isDirectory: true)
                    .appendingPathComponent(binaryName)
            )
        }

        // 3. Common Homebrew & system paths
        let systemPaths = [
            "/opt/homebrew/bin/\(binaryName)",
            "/usr/local/bin/\(binaryName)",
            "/usr/bin/\(binaryName)"
        ]
        for path in systemPaths {
            candidates.append(URL(fileURLWithPath: path))
        }

        for url in candidates {
            if fm.isExecutableFile(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    static func fetchVersion(of binaryURL: URL) async -> String? {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = binaryURL
            process.arguments = ["--version"]

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()

            process.terminationHandler = { _ in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .components(separatedBy: .newlines)
                    .first
                continuation.resume(returning: output)
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: nil)
            }
        }
    }

    /// Downloads the latest official standalone yt-dlp_macos binary into Application Support.
    static func updateYtDlp() async throws -> URL {
        guard let downloadURL = URL(string: "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos") else {
            throw NSError(domain: "BinaryLocator", code: 1, userInfo: [NSLocalizedDescriptionKey: "잘못된 업데이트 URL입니다."])
        }

        let (tempURL, response) = try await URLSession.shared.download(from: downloadURL)
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            throw NSError(
                domain: "BinaryLocator",
                code: httpResponse.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "다운로드 서버 응답 오류 (HTTP \(httpResponse.statusCode))"]
            )
        }

        let fm = FileManager.default
        let binDir = appSupportBinDirectory
        try fm.createDirectory(at: binDir, withIntermediateDirectories: true)

        let destination = binDir.appendingPathComponent("yt-dlp")
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        try fm.moveItem(at: tempURL, to: destination)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: destination.path)

        return destination
    }
}
