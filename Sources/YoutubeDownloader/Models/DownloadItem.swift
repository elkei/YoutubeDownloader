import Foundation

enum DownloadFormat: String, CaseIterable, Identifiable {
    case mp4 = "MP4"
    case mp3 = "MP3"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .mp4: return "영상 (MP4)"
        case .mp3: return "오디오 (MP3)"
        }
    }

    var iconName: String {
        switch self {
        case .mp4: return "film"
        case .mp3: return "music.note"
        }
    }
}

enum VideoQuality: String, CaseIterable, Identifiable {
    case best = "best"
    case p1080 = "1080p"
    case p720 = "720p"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .best: return "최고화질"
        case .p1080: return "1080p"
        case .p720: return "720p"
        }
    }
}

enum DownloadStatus: Equatable {
    case preparing
    case downloading
    case converting
    case completed
    case failed(String)
    case cancelled

    var isActive: Bool {
        switch self {
        case .preparing, .downloading, .converting:
            return true
        case .completed, .failed, .cancelled:
            return false
        }
    }

    var label: String {
        switch self {
        case .preparing: return "정보 확인 중..."
        case .downloading: return "다운로드 중"
        case .converting: return "변환/병합 중..."
        case .completed: return "완료"
        case .failed: return "실패"
        case .cancelled: return "취소됨"
        }
    }
}

struct DownloadItem: Identifiable, Equatable {
    let id: UUID
    let url: String
    var title: String
    let format: DownloadFormat
    let quality: VideoQuality
    var progress: Double
    var speed: String
    var eta: String
    var status: DownloadStatus
    var outputPath: String?
    let createdAt: Date

    init(
        id: UUID = UUID(),
        url: String,
        title: String = "제목 불러오는 중...",
        format: DownloadFormat,
        quality: VideoQuality
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.format = format
        self.quality = quality
        self.progress = 0
        self.speed = ""
        self.eta = ""
        self.status = .preparing
        self.outputPath = nil
        self.createdAt = Date()
    }
}
