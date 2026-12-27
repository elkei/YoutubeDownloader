// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "YoutubeDownloader",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "YoutubeDownloader",
            targets: ["YoutubeDownloader"]
        )
    ],
    targets: [
        .executableTarget(
            name: "YoutubeDownloader",
            path: "Sources/YoutubeDownloader"
        )
    ]
)
