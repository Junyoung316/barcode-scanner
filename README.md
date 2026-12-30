# 라벨 스캐너

[바코드 라벨 프린터](https://github.com/Junyoung316/barcode-label-printer)와 같은 구글 시트로 상품을 **조회**하고, 상품에 붙인 라벨이 맞는지 **검수**하는 Android·iPhone 앱입니다. 상품 등록·수정·삭제와 사진 올리기도 앱에서 할 수 있습니다.

별도 서버 없이, 구글 로그인으로 받은 권한으로 내 시트와 드라이브에 직접 연결합니다.

## 주요 기능

- **조회:** 바코드를 스캔하면 상품명, 옵션, 이미지를 보여 줍니다. 카메라, 블루투스 스캐너, 직접 입력을 모두 쓸 수 있습니다.
- **검수:** 기준 상품을 정하고 라벨을 연속으로 스캔하면 일치·불일치를 판정합니다. 결과마다 소리와 진동이 달라서 화면을 계속 보지 않아도 됩니다.
- **상품 관리:** 시트에 없는 바코드는 바로 등록하고, 있는 상품은 고치거나 지울 수 있습니다. 라벨 프린터가 읽는 상품명 열도 함께 채웁니다.
- **상품 사진:** 사진을 찍거나 앨범에서 고르면 내 구글 드라이브에 올리고 링크를 시트에 넣습니다. 이미지 URL을 직접 넣어도 됩니다.
- **오프라인 사용:** 한 번 불러온 상품은 인터넷이 끊겨도 조회·검수할 수 있습니다. 조회·검수 기록은 모아 두었다가 연결되면 시트로 보냅니다.
- **배터리 절약:** 60초 동안 바코드가 안 보이면 카메라를 끕니다. 화면을 누르면 다시 켜집니다.

읽을 수 있는 바코드 형식은 EAN-13, EAN-8, CODE-128, UPC-A입니다.

## 설치

<p>
  <a href="https://github.com/Junyoung316/barcode-scanner/releases/latest"><img src="https://img.shields.io/badge/Android_7.0%2B-%EB%8B%A4%EC%9A%B4%EB%A1%9C%EB%93%9C-1F4FD1?style=for-the-badge&logo=android&logoColor=white" alt="Android 7.0 이상 다운로드" height="36"></a>
</p>

<a href="https://github.com/Junyoung316/barcode-scanner/releases"><img src="https://img.shields.io/github/v/release/Junyoung316/barcode-scanner?style=flat-square&label=%EC%B5%9C%EC%8B%A0%20%EB%B2%84%EC%A0%84" alt="최신 버전"></a>

> **배포된 APK는 작성자가 테스트 사용자로 등록한 구글 계정으로만 로그인할 수 있습니다.** 그 밖의 계정으로 쓰려면 아래 [개발](#개발)을 따라 본인의 Google Cloud 프로젝트로 직접 빌드하세요.

- **Android:** 위 버튼으로 연 페이지에서 `.apk` 파일을 휴대폰에 받아 실행합니다. "출처를 알 수 없는 앱" 경고가 뜨면 설치를 허용하세요. 새 버전은 지우지 말고 덮어 설치해야 시트 설정과 아직 보내지 않은 기록이 남습니다.
- **iPhone:** 배포 파일이 없어 Mac에서 직접 빌드해 설치해야 합니다. iOS 15.0 이상이 필요합니다.

> 현재 시험 배포 단계입니다. iPhone에서는 실기기로 확인했고, Android에서는 설치·로그인·시트 연결까지만 확인했습니다.

## 사용 방법

1. **로그인:** 시트를 편집할 수 있는 구글 계정으로 로그인합니다.
2. **시트 연결:**
   1. 브라우저 주소창의 구글 시트 주소를 붙여 넣고 **시트 불러오기**를 누릅니다.
   2. **상품 정보** 탭과 **기록 남길 곳**을 고릅니다.
   3. 상품명, 바코드 등의 열이 맞는지 확인하고 **이 시트 사용**을 누릅니다.
3. **조회:** 스캔 화면에서 바코드를 흰 모서리 프레임 안에 맞춥니다. 프레임 밖의 바코드는 읽지 않습니다. 라벨이 안 읽히면 **직접 입력**을 누르세요.
4. **검수:**
   1. 스캔 화면 위쪽에서 **검수**를 고릅니다.
   2. 기준 상품을 목록에서 고르거나 라벨을 스캔한 뒤 검수를 시작합니다.
   3. 라벨을 하나씩 스캔합니다. 불일치가 나오면 **라벨 다시 스캔**(기록하지 않음)이나 **기록하고 넘기기**를 누릅니다.
5. **기록 확인:** 기록 화면에서 지난 스캔과 시트 전송 상태를 봅니다. **지금 보내기**로 바로 보낼 수도 있습니다.

### 상품 등록·수정·삭제

- **등록:** 조회에서 시트에 없는 바코드가 나오거나 **상품 등록**을 누르면 상품 탭 맨 아래에 추가합니다.
- **수정:** 조회 결과의 **수정**에서 상품명, 옵션, 이미지를 고칩니다. 바코드는 고칠 수 없습니다.
- **삭제:** 시트에서 그 바코드의 행을 지웁니다. **앱에서 되돌릴 수 없습니다.** 드라이브 사진과 스캔 기록은 남습니다.
- 같은 바코드가 여러 행에 있으면 수정과 삭제가 **그 행 모두**에 적용됩니다.
- 라벨 프린터에서는 **다시 불러오기**를 하면 바뀐 내용이 반영됩니다.

### 데이터 형식

상품 탭의 첫 행이 헤더이고, `상품명`과 `바코드` 열이 있으면 됩니다. 열 이름이 다르면 앱에서 직접 고를 수 있습니다.

| 상품명 | 옵션 | 바코드 | 이미지 URL |
|---|---|---|---|
| 샘플 텀블러 | 화이트 350ml | 8801234567893 | https://… |
| 샘플 에코백 | 네이비 L | S0012345678901 | https://… |

**라벨 프린터와 함께 쓸 때:** 라벨 프린터는 `상품명` 열 하나만 읽고, `/` 앞을 첫 줄, 뒤를 둘째 줄로 찍습니다. 상품 이름 열을 `상품`처럼 따로 두고 **라벨 출력용 상품명**에 `상품명` 열을 연결하면, 등록·수정할 때 `상품 / 옵션` 형태로 자동으로 채웁니다.

| 상품 | 옵션 | 상품명 | 바코드 | 이미지 URL |
|---|---|---|---|---|
| 샘플 텀블러 | 화이트 350ml | 샘플 텀블러 / 화이트 350ml | 8801234567893 | https://… |

**기록 탭:** 빈 탭을 하나 만들어 연결하면 첫 전송 때 헤더를 쓰고 아래로 쌓습니다. 열은 `시각`, `종류`, `바코드`, `상품명`, `옵션`, `검수 기준 바코드`, `작업자`입니다.

### 상품 사진

- 앱에서 올린 사진은 내 드라이브의 **라벨 스캐너 이미지** 폴더에 저장되고, **"링크가 있는 모든 사용자 - 뷰어"로 자동 공유됩니다.** 링크를 아는 사람은 누구나 볼 수 있으니 공개해도 되는 사진만 올리세요.
- 드라이브에 직접 올린 사진의 링크를 시트에 넣을 때는 파일이나 폴더를 같은 방식으로 공유해야 앱에서 보입니다.
- 회사(Google Workspace) 계정은 관리자가 외부 링크 공유를 막아 두면 앱에서 사진이 보이지 않습니다. 관리자에게 허용을 요청하거나 이미지 URL을 직접 넣으세요.

## 권한과 데이터

| 권한 | 쓰는 곳 |
|---|---|
| 구글 시트 읽기·쓰기 (`spreadsheets`) | 상품 읽기·등록·수정·삭제, 기록 남기기 |
| 앱이 만든 드라이브 파일 (`drive.file`) | 상품 사진 올리기. 처음 사진을 올릴 때만 요청 |
| 카메라, 사진 | 바코드 스캔, 상품 사진 찍기·고르기 |

- `spreadsheets`는 구글 정책상 계정의 모든 시트에 대한 권한이지만, 앱은 연결한 시트만 읽고 씁니다.
- 작성자가 운영하는 서버는 없습니다. 상품 목록, 기록, 설정은 휴대폰과 내 구글 계정에만 저장됩니다.

## 개발

Flutter 3.32 이상이 필요합니다. iPhone용 빌드는 Mac과 Xcode도 있어야 합니다.

```bash
git clone https://github.com/Junyoung316/barcode-scanner.git
cd barcode-scanner
flutter pub get
```

### Google Cloud 설정

1. [Google Cloud Console](https://console.cloud.google.com/)에서 프로젝트를 만들고 **Google Sheets API**와 **Google Drive API**를 사용 설정합니다.
2. **OAuth 동의 화면**을 만듭니다.
   - 회사가 Google Workspace를 쓰면 "내부", 아니면 "외부 + 테스트"로 두고 쓸 사람의 계정을 **테스트 사용자**로 등록합니다. "외부 + 테스트"에서는 7일마다 다시 로그인해야 합니다.
   - 범위에 `.../auth/spreadsheets`와 `.../auth/drive.file`을 추가합니다.
3. **OAuth 클라이언트 ID**를 만듭니다.
   - **웹 애플리케이션:** `WEB_CLIENT_ID`로 씁니다. Android 로그인에 꼭 필요합니다.
   - **Android:** 패키지 이름 `io.github.junyoung316.barcode_scanner`와 서명 키의 SHA-1을 등록합니다. SHA-1은 `cd android && ./gradlew signingReport`로 확인합니다.
   - **iOS:** 앱의 번들 ID를 등록합니다.

### iOS 설정

저장소에는 작성자의 값이 들어 있으므로 본인 값으로 바꿔야 합니다. Xcode의 **Signing & Capabilities**에서 팀과 번들 ID를 바꾸고, `ios/Runner/Info.plist`에 iOS 클라이언트 ID를 넣으세요.

```xml
<key>GIDClientID</key>
<string>여기에_IOS_CLIENT_ID</string>

<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleTypeRole</key>
    <string>Editor</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <!-- iOS 클라이언트 ID 를 거꾸로 쓴 값: com.googleusercontent.apps.XXXX -->
      <string>com.googleusercontent.apps.여기에_ID_앞부분</string>
    </array>
  </dict>
</array>
```

### 실행

```bash
flutter devices        # 기기 ID 확인

# Android
flutter run --release -d <기기 ID> --dart-define=WEB_CLIENT_ID=xxxx.apps.googleusercontent.com

# iPhone
flutter run --release -d <기기 ID>
```

- 카메라와 화면 전환은 **릴리즈 모드로 확인하세요.** 디버그 모드에서는 드러나지 않는 카메라 문제가 있습니다.
- `flutter install`은 앱을 지웠다가 다시 설치해서 시트 설정과 보내지 않은 기록이 사라집니다. 다시 설치할 때도 `flutter run --release`를 쓰세요.
- iPhone을 처음 연결하면 **설정 › 개인정보 보호 및 보안 › 개발자 모드**를 켜야 합니다.

### APK 빌드

```bash
flutter build apk --release --dart-define=WEB_CLIENT_ID=xxxx.apps.googleusercontent.com
# build/app/outputs/flutter-apk/app-release.apk
```

- `android/key.properties`가 없으면 디버그 키로 서명합니다. 서명 키가 바뀌면 기존 앱에 덮어 설치할 수 없습니다.
- 새 버전을 낼 때는 `pubspec.yaml`의 `version`을 올리세요. `+` 뒤의 빌드 번호도 올려야 합니다.

### 코드·아이콘 다시 만들기

```bash
dart run build_runner build -d     # lib/data/db.dart 의 테이블을 고친 뒤 (db.g.dart 생성)
dart run flutter_launcher_icons    # assets/icon 의 그림을 바꾼 뒤
```

테이블 구조를 바꿨다면 `schemaVersion`을 올리고 마이그레이션도 추가하세요.

### 구조

```
lib/
  main.dart                 로그인 · 시트 설정 여부로 첫 화면 결정, 앱 열 때 동기화
  config.dart               클라이언트 ID(--dart-define), 권한, 기본 열 이름, 카메라 절전 시간, 드라이브 폴더 이름
  providers.dart            Riverpod 프로바이더
  data/
    auth.dart               google_sign_in 7 래퍼 (토큰은 SDK 가 관리, 드라이브 권한은 필요할 때 추가 요청)
    sheets_repo.dart        Sheets API (상품 읽기 · 추가 · 수정 · 삭제, 기록 추가), 401 이면 토큰 비우고 1회 재시도
    drive_repo.dart         상품 사진을 드라이브 "라벨 스캐너 이미지" 폴더에 올리고 링크 공유
    sync.dart               상품 다시 읽기 / 기록 대기열 보내기 / 상품 등록 · 수정 · 삭제
    db.dart                 drift 테이블 (Products, ScanLogs, Prefs)
    db.g.dart               db.dart 에서 build_runner 로 생성 (직접 고치지 않음)
    settings.dart           설정 키, 시트 주소 → ID 파싱
  ui/
    theme.dart              색상 · 테마
    widgets.dart            공통 위젯, 이미지 주소 변환, 공용 팝업 (확인 · 입력 · 진행 중)
    home_shell.dart         하단 탭 (스캔 · 기록 · 설정)
    scan/scan_page.dart     조회 / 검수 전환, 블루투스 스캐너 입력, 카메라 하나를 모든 화면이 공유
    scan/scan_controller.dart  스캔 처리 로직 (중복 무시, 검수 기준 고르기 · 판정, 소리·진동)
    scan/scan_feedback.dart 스캔 효과음 · 진동
    scan/viewfinder.dart    카메라 + 스캔 프레임(이 안만 인식), 절전, 백그라운드에서 검은 화면
    scan/register_product_page.dart  상품 등록 · 수정 · 삭제
    scan/lookup_card.dart   조회 결과 (수정 버튼, 사진을 누르면 이미지 넣기/바꾸기)
    scan/product_image.dart 사진 찍기 · 앨범 · URL 로 이미지 넣기
    scan/verify_select_view.dart  검수할 상품 고르기 (목록 · 스캔)
    scan/verify_panel.dart  검수 일치 / 불일치
    history_page.dart       기록 + 전송 대기
    settings_page.dart      계정 · 시트 · 스캔 설정
    sheet_picker_page.dart  시트 바꾸기 · 열 연결
    logout_sheet.dart       로그아웃 확인
    login_page.dart         로그인
assets/
  sounds/                   scan_ok.wav · scan_fail.wav
  icon/                     앱 아이콘 원본
```

## 면책 안내

이 프로그램은 무료로, **있는 그대로** 제공됩니다. 작성자는 프로그램이 오류 없이 동작하거나 특정 용도에 맞는다고 보증하지 않습니다.

- 검수 결과는 **보조 수단**으로만 쓰세요. 중요한 출고나 입고 전에는 상품과 라벨을 직접 확인하세요.
- 앱은 연결한 구글 시트를 **직접 고치고 지웁니다.** 중요한 시트는 미리 사본을 만들어 두세요.
- 프로그램 사용으로 생긴 손해에 대해 작성자는 책임지지 않습니다. 예: 잘못된 검수 판정, 재고·입고·배송 오류, 판매 채널의 바코드 반려, 시트·사진 등 데이터 손실.

자세한 법적 조건은 [LICENSE](LICENSE)의 영문 원문이 우선합니다.

## 라이선스

[MIT + Commons Clause](LICENSE)

- 누구나 자유롭게 쓰고, 고치고, 다시 배포할 수 있습니다. 회사나 가게의 업무용으로 써도 됩니다.
- **이 프로그램을 판매하는 것은 금지합니다.** 이 프로그램이나, 이 프로그램이 핵심인 유료 서비스(설치·호스팅·지원 대행 포함)로 돈을 받을 수 없습니다.
- 배포할 때는 LICENSE 파일의 저작권 및 Commons Clause 문구를 함께 포함해야 합니다.

앱에 쓰인 라이브러리와 글꼴은 각자의 라이선스를 따릅니다. 주요 목록은 [LICENSE](LICENSE) 아래쪽에 있습니다.
