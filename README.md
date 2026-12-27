# YouTube Downloader (macOS 메뉴바 앱)

유튜브 주소를 붙여넣어 영상(MP4) 또는 오디오(MP3)를 빠르게 다운로드할 수 있는 네이티브 macOS 메뉴바 앱입니다.

## 주요 기능
- 상단 메뉴바 상주 (Dock 아이콘 없음, 다운로드 중 메뉴바에 진행률 표시)
- 영상(MP4: 최고화질 / 1080p / 720p) 및 오디오(MP3) 선택 다운로드
- 클립보드에 복사된 유튜브 주소 자동 채우기
- 백그라운드 다운로드, 진행률/속도/남은 시간 표시, 완료 시 macOS 알림
- 저장 폴더 지정 (기본: `~/Downloads`) 및 Finder에서 바로 보기
- 앱 내 `yt-dlp` 엔진 원클릭 업데이트

## 빌드 및 배포 방법

### 1. 독립 실행형 바이너리 준비 (배포용)
다른 맥에서도 Homebrew 없이 바로 실행되게 하려면 `vendor/bin/`에 독립 실행형 `yt-dlp`, 정적 `ffmpeg`, 그리고 유튜브 JS 챌린지 해독용 `deno`를 먼저 받아둡니다.

```bash
chmod +x Scripts/*.sh
./Scripts/fetch_binaries.sh
```

> **참고**: 로컬 개발/개인 테스트만 할 경우 Homebrew(`brew install yt-dlp ffmpeg`)로 설치된 바이너리도 자동으로 인식합니다.

### 2. `.app` 빌드
```bash
./Scripts/build_app.sh 1.0.0
open dist/YoutubeDownloader.app
```

### 3. 배포용 `.dmg` 생성
```bash
./Scripts/create_dmg.sh 1.0.0
```
생성된 `dist/YoutubeDownloader-1.0.0.dmg` 파일을 공유할 수 있습니다.

## 처음 실행 시 macOS 보안 경고 안내
Apple Developer 공증(Notarization)이 없는 배포 파일의 경우, 처음 열 때 **"확인되지 않은 개발자"** 경고가 나타날 수 있습니다.
1. `YoutubeDownloader.app`을 **우클릭(Control + 클릭) → 열기**
2. 또는 **시스템 설정 → 개인정보 보호 및 보안** 하단에서 **확인 없이 열기**를 클릭해 주세요.

## 주의사항
- 이 앱은 개인 학습·백업 등 합법적인 범위 내에서의 사용을 전제로 합니다. 저작권이 있는 콘텐츠의 무단 배포를 삼가 주세요.
- 내장된 `yt-dlp`와 `ffmpeg`는 각 오픈소스 라이선스를 따릅니다.
