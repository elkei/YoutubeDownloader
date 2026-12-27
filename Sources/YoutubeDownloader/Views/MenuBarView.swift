import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var manager: DownloadManager

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            Divider()

            VStack(spacing: 0) {
                settingsSection
                Divider()
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .preference(key: SettingsHeightPreferenceKey.self, value: proxy.size.height)
                }
            )
            .frame(height: manager.showSettings ? manager.settingsSectionHeight : 0, alignment: .top)
            .clipped()
            .opacity(manager.showSettings ? 1 : 0)

            inputSection
            Divider()
            downloadsSection
            Divider()
            footerSection
        }
        .frame(width: 360)
        .onPreferenceChange(SettingsHeightPreferenceKey.self) { height in
            if height > 0 && abs(height - manager.settingsSectionHeight) > 0.5 {
                manager.settingsSectionHeight = height
            }
        }
        .onAppear {
            manager.checkClipboardIfNeeded()
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.red)

            Text("YouTube Downloader")
                .font(.system(size: 13, weight: .semibold))

            Spacer()

            Button {
                manager.openDownloadDirectory()
            } label: {
                Image(systemName: "folder")
                    .font(.system(size: 12))
            }
            .buttonStyle(.borderless)
            .help("저장 폴더 열기")

            Button {
                withAnimation(.easeInOut(duration: 0.22)) {
                    manager.showSettings.toggle()
                }
            } label: {
                Image(systemName: manager.showSettings ? "gearshape.fill" : "gearshape")
                    .font(.system(size: 12))
                    .foregroundStyle(manager.showSettings ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.borderless)
            .help("설정 및 엔진 관리")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Save Directory
            VStack(alignment: .leading, spacing: 4) {
                Text("저장 폴더")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    Text(abbreviatedPath(manager.downloadDirectory.path))
                        .font(.system(size: 11, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.primary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 6))

                    Button("변경") {
                        manager.chooseDownloadDirectory()
                    }
                    .controlSize(.small)
                }
            }

            // Clipboard Toggle
            Toggle(isOn: $manager.autoPasteClipboard) {
                Text("클립보드 유튜브 주소 자동 채우기")
                    .font(.system(size: 12))
            }
            .toggleStyle(.checkbox)

            Divider()

            // Engine Status
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("엔진 상태")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        manager.updateYtDlpEngine()
                    } label: {
                        if manager.isUpdatingEngine {
                            ProgressView()
                                .controlSize(.mini)
                        } else {
                            Text("yt-dlp 업데이트")
                                .font(.caption)
                        }
                    }
                    .controlSize(.small)
                    .disabled(manager.isUpdatingEngine)
                }

                HStack(spacing: 10) {
                    engineBadge(
                        name: "yt-dlp",
                        isAvailable: manager.ytDlpPath != nil,
                        detail: manager.ytDlpVersion
                    )
                    engineBadge(
                        name: "ffmpeg",
                        isAvailable: manager.ffmpegPath != nil,
                        detail: manager.ffmpegPath != nil ? "OK" : "미설치"
                    )
                    engineBadge(
                        name: manager.jsRuntimeName ?? "deno",
                        isAvailable: manager.jsRuntimePath != nil,
                        detail: manager.jsRuntimePath != nil ? "OK" : "미설치"
                    )
                }

                if let statusMsg = manager.engineStatusMessage {
                    Text(statusMsg)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.primary.opacity(0.025))
    }

    private func engineBadge(name: String, isAvailable: Bool, detail: String?) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(isAvailable ? Color.green : Color.orange)
                .frame(width: 6, height: 6)
            Text(name)
                .font(.system(size: 11, weight: .medium))
            if let detail, !detail.isEmpty {
                Text("(\(detail))")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    // MARK: - Input

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // URL Input Field
            HStack(spacing: 6) {
                TextField("유튜브 주소를 붙여넣으세요...", text: $manager.urlInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .onSubmit {
                        manager.startDownload()
                    }

                if !manager.urlInput.isEmpty {
                    Button {
                        manager.urlInput = ""
                        manager.inputError = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help("입력 지우기")
                }

                Button {
                    manager.checkClipboardIfNeeded(force: true)
                } label: {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 12))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("클립보드에서 붙여넣기")
            }

            if let error = manager.inputError {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption2)
                    Text(error)
                        .font(.caption2)
                        .lineLimit(2)
                }
                .foregroundStyle(.red)
            }

            if manager.ytDlpPath == nil {
                HStack(spacing: 6) {
                    Image(systemName: "wrench.and.screwdriver")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                    Text("yt-dlp 엔진이 필요합니다.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("자동 설치") {
                        manager.updateYtDlpEngine()
                    }
                    .controlSize(.mini)
                    .disabled(manager.isUpdatingEngine)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.orange.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            // Format Picker
            Picker("포맷", selection: $manager.selectedFormat) {
                ForEach(DownloadFormat.allCases) { format in
                    Text(format.displayName).tag(format)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            // Quality Picker (MP4) or Audio Info (MP3)
            if manager.selectedFormat == .mp4 {
                HStack(spacing: 8) {
                    Text("화질")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker("화질", selection: $manager.selectedQuality) {
                        ForEach(VideoQuality.allCases) { quality in
                            Text(quality.displayName).tag(quality)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "waveform")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(manager.ffmpegPath != nil ? "최고 음질 MP3 오디오로 추출합니다." : "MP3 변환을 위해 ffmpeg가 필요합니다.")
                        .font(.caption2)
                        .foregroundStyle(manager.ffmpegPath != nil ? Color.secondary : Color.orange)
                }
            }

            // Download Action Button
            Button {
                manager.startDownload()
            } label: {
                HStack {
                    Image(systemName: "arrow.down.circle.fill")
                    Text("다운로드 시작")
                        .fontWeight(.medium)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
            .disabled(manager.urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || manager.ytDlpPath == nil)
        }
        .padding(14)
    }

    // MARK: - Downloads List

    private var downloadsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("다운로드 목록")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(.secondary)

                if manager.activeDownloadCount > 0 {
                    Text("\(manager.activeDownloadCount)개 진행 중")
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.15))
                        .foregroundStyle(Color.accentColor)
                        .clipShape(Capsule())
                }

                Spacer()

                if manager.downloads.contains(where: { !$0.status.isActive }) {
                    Button("완료 항목 지우기") {
                        manager.clearFinishedDownloads()
                    }
                    .buttonStyle(.borderless)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)

            if manager.downloads.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "tray")
                        .font(.system(size: 20))
                        .foregroundStyle(.tertiary)
                    Text("최근 다운로드 내역이 없습니다.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(manager.downloads) { item in
                            DownloadRowView(
                                item: item,
                                onCancel: { manager.cancelDownload(id: item.id) },
                                onReveal: { manager.revealInFinder(item: item) },
                                onRetry: { manager.retryDownload(item: item) },
                                onRemove: { manager.removeItem(id: item.id) }
                            )
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
                }
                .frame(height: min(CGFloat(manager.downloads.count) * 76, 220))
            }
        }
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack {
            Button {
                manager.openDownloadDirectory()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "folder.fill")
                        .font(.caption2)
                    Text(abbreviatedPath(manager.downloadDirectory.path))
                        .font(.caption2)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("저장 폴더 열기")

            Spacer()

            Button("종료") {
                manager.cancelAllDownloads()
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

private struct DownloadRowView: View {
    let item: DownloadItem
    let onCancel: () -> Void
    let onReveal: () -> Void
    let onRetry: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: item.format.iconName)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.tail)

                    HStack(spacing: 6) {
                        Text(item.format == .mp4 ? "\(item.format.rawValue) · \(item.quality.displayName)" : item.format.rawValue)
                            .font(.system(size: 10, weight: .medium))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.primary.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 4))

                        statusText
                    }
                }

                Spacer(minLength: 4)

                actionButtons
            }

            if item.status.isActive {
                if item.status == .preparing {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .controlSize(.small)
                } else {
                    ProgressView(value: item.progress)
                        .progressViewStyle(.linear)
                        .controlSize(.small)
                }
            }

            if case let .failed(reason) = item.status {
                Text(reason)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
        }
        .padding(9)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private var statusText: some View {
        switch item.status {
        case .preparing:
            Text("정보 확인 중...")
                .font(.caption2)
                .foregroundStyle(.secondary)
        case .downloading:
            let pct = Int(item.progress * 100)
            let details = [
                "\(pct)%",
                item.speed.isEmpty ? nil : item.speed,
                item.eta.isEmpty ? nil : "남은 시간 \(item.eta)"
            ].compactMap { $0 }.joined(separator: " · ")
            Text(details)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        case .converting:
            Text("병합/변환 중...")
                .font(.caption2)
                .foregroundStyle(.orange)
        case .completed:
            HStack(spacing: 3) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("완료")
                    .foregroundStyle(.green)
            }
            .font(.caption2)
        case .failed:
            HStack(spacing: 3) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.red)
                Text("실패")
                    .foregroundStyle(.red)
            }
            .font(.caption2)
        case .cancelled:
            Text("취소됨")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        HStack(spacing: 4) {
            if item.status.isActive {
                Button(action: onCancel) {
                    Image(systemName: "stop.circle")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help("다운로드 취소")
            } else {
                if item.status == .completed {
                    Button(action: onReveal) {
                        Image(systemName: "magnifyingglass.circle")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.borderless)
                    .help("Finder에서 보기")
                } else {
                    Button(action: onRetry) {
                        Image(systemName: "arrow.clockwise.circle")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.borderless)
                    .help("다시 시도")
                }

                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.borderless)
                .help("목록에서 제거")
            }
        }
    }
}

private struct SettingsHeightPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 {
            value = next
        }
    }
}
