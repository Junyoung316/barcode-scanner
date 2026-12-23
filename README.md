# 라벨 스캐너

라벨 프린터와 같은 구글 시트로 상품을 **조회**하고, 붙인 라벨을 **검수**하는 Flutter 앱입니다.
서버 없이 앱이 구글 로그인으로 받은 권한으로 Sheets API 를 직접 호출합니다.

| 구분 | 사용 |
|---|---|
| 앱 | Flutter (Android + iOS) |
| 상태 관리 | flutter_riverpod 3 |
| 로그인 | google_sign_in 7 (+ extension_google_sign_in_as_googleapis_auth) |
| 시트 | googleapis (Sheets v4) — `spreadsheets` 권한 하나만 요청 |
| 스캔 | mobile_scanner 7 (Android ML Kit / iOS Vision) + 블루투스 HID 스캐너 |
| 로컬 DB | drift (상품 캐시, 기록 전송 대기열, 설정) |
| 효과음 | audioplayers (assets/sounds 의 성공·실패음, 무음 모드에서도 재생) |

---

## 진행 상황

- [x] 프로젝트 생성 · Android/iOS 설정 (패키지 `io.github.junyoung316.barcode_scanner`)
- [x] 로그인 · 시트 연결 · 조회 · 검수 · 기록 전송 · 설정
- [x] 시트에 없는 상품 바로 등록, 스캔 효과음
- [x] 백그라운드에서 카메라 화면 가리기
- [x] 실기기 테스트
- [ ] 자동 테스트 (`test/` 비어 있음)
- [ ] 배포 (플레이 내부 테스트 / TestFlight)

## 1. 프로젝트 준비 (Mac)

Android/iOS 폴더는 이미 만들어져 있습니다. 새로 받았다면:

```bash
cd barcode_scanner
flutter pub get
dart run build_runner build -d      # lib/data/db.g.dart 생성 (drift)
```

> **`lib/data/db.dart` 의 테이블을 고쳤다면** 위 `build_runner` 명령을 다시 실행해서
> `db.g.dart` 를 새로 만들어야 합니다. 테이블 구조를 바꿨다면 `schemaVersion` 도 올리고 마이그레이션을 추가하세요.

## 2. Google Cloud 설정

1. Google Cloud Console 에서 프로젝트를 만들고 **Google Sheets API** 와 **Google Drive API** 를 사용 설정합니다.
   (Drive 는 상품 사진 올리기에만 씁니다)
2. **OAuth 동의 화면**: 사용자 유형은 회사가 Google Workspace 면 "내부", 아니면 "외부 + 테스트" 로 두고
   같이 쓸 사람의 구글 계정을 **테스트 사용자**로 등록합니다. 범위에 `.../auth/spreadsheets` 와 `.../auth/drive.file` 을 추가합니다.
   (`drive.file` 은 처음 사진을 올릴 때만 추가로 요청합니다)
3. **OAuth 클라이언트 ID** 를 3개 만듭니다.
   - **웹 애플리케이션** → 이 ID 를 `WEB_CLIENT_ID` 로 씁니다 (Android 로그인에 꼭 필요).
   - **Android** → 패키지 이름 + SHA-1. SHA-1 은 아래 두 개를 **모두** 등록하세요.
     - 디버그 키: `cd android && ./gradlew signingReport`
     - 플레이 앱 서명 키: 플레이 콘솔 › 앱 무결성 › 앱 서명 (플레이로 배포한 뒤)
   - **iOS** → 번들 ID. 이 ID 를 `IOS_CLIENT_ID` 로 씁니다.

## 3. Android 설정

`android/app/build.gradle.kts`
```kotlin
defaultConfig {
    minSdk = 24          // google_sign_in 최소 버전
}
```

`android/app/src/main/AndroidManifest.xml` 의 `<manifest>` 바로 아래 (릴리스 빌드에서 인터넷 사용)
```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

## 4. iOS 설정

`ios/Podfile` 맨 위
```ruby
platform :ios, '15.0'
```

`ios/Runner/Info.plist` 의 `<dict>` 안
```xml
<key>NSCameraUsageDescription</key>
<string>바코드 스캔을 위해 카메라를 사용합니다.</string>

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

## 5. 실행

```bash
flutter run \
  --dart-define=WEB_CLIENT_ID=xxxx.apps.googleusercontent.com \
  --dart-define=IOS_CLIENT_ID=yyyy.apps.googleusercontent.com
```

처음 실행하면: 로그인 → **시트 연결하기** (시트 주소 붙여넣기 → 상품 탭 · 기록 탭 → 열 연결) → 스캔 화면.

### 주요 동작
- **조회**: 바코드를 스캔하면 상품명 · 옵션 · 이미지를 보여 줍니다. 카메라, 블루투스 스캐너, 직접 입력 모두 됩니다.
- **검수**: 기준 상품을 고른 뒤 라벨을 연속 스캔하면 일치 / 불일치를 판정합니다.
- **상품 등록**: 조회에서 시트에 없는 바코드가 나오면 바로 상품 탭 맨 아래에 추가할 수 있습니다.
  시트 머리글 순서에 맞춰 칸을 채우고, 값은 RAW 로 넣어 수식으로 실행되거나 숫자 바코드가 지수 표기로 바뀌지 않습니다.
- **상품 수정 · 삭제**: 조회 결과의 **수정** 버튼으로 이미 있는 상품의 상품명 · 옵션 · 이미지를 고치거나,
  **상품 삭제**로 시트 상품 탭에서 그 바코드 행을 지웁니다(확인 후, 되돌릴 수 없음. 드라이브 사진과 스캔 기록은 남음).
  시트에서 같은 바코드인 행을 바꾸고, 라벨 출력용 상품명 열도 `상품 / 옵션` 으로 맞춥니다. 바코드는 고칠 수 없습니다.
- **상품 이미지**: 이미지 칸에 URL 을 넣거나, 앱에서 사진을 찍거나 앨범에서 골라 내 구글 드라이브에 올립니다.
  올린 사진은 "링크가 있는 모든 사용자" 보기로 공유되고 그 링크가 시트에 들어갑니다. 조회 결과의 사진을 누르면 바꿀 수 있습니다.
  드라이브 공유 링크(`…/file/d/ID/view`)는 앱이 썸네일 주소로 바꿔 보여 줍니다.
  > **회사(Google Workspace) 계정 주의**: 관리자가 외부 링크 공유를 막아 둔 경우
  > 사진은 드라이브에 올라가지만 "링크가 있는 모든 사용자" 공유가 되지 않아 **앱에서 이미지가 보이지 않습니다**
  > (앱이 "링크 공유가 막혀 있어요" 안내를 띄웁니다). 이때는 관리자에게 외부 링크 공유 허용을 요청하거나,
  > 공유가 허용된 개인 계정을 쓰거나, 이미지 URL 을 직접 넣어야 합니다.
  > 드라이브 앱·웹으로 직접 올린 파일은 자동 공유되지 않으니, 그 파일(또는 폴더)을 "링크가 있는 모든 사용자"로 공유해 주세요.
- **효과음 · 진동**: 성공 / 실패마다 다른 소리와 진동이 납니다. 설정에서 각각 끌 수 있습니다.
  무음 모드에서도 들리고, 다른 앱의 음악은 끊지 않습니다.
- **백그라운드**: 앱이 뒤로 가면 카메라가 멈추고, 카메라 영역이 검은 화면으로 바뀝니다(앱 전환기 미리보기 포함).
  앱으로 돌아오면 카메라가 다시 켜집니다. 손전등은 꺼진 상태로 돌아옵니다.
- **동기화**: 앱을 열거나 돌아올 때 대기 중인 기록을 보내고, 10분이 지났으면 상품 목록을 다시 읽습니다.
  오프라인이면 캐시로 계속 쓰고, 기록은 대기열에 쌓아 두었다가 나중에 보냅니다.

## 6. 시트 형식

상품 탭 첫 줄이 열 이름이어야 합니다. 기본으로 아래 이름을 찾고, 다르면 앱에서 직접 고를 수 있습니다.

| 상품명 | 옵션 | 바코드 | 이미지 URL |
|---|---|---|---|
| 그린유니언 레인코트 | L 1개 그레이 | S0038159167725 | https://… |

**라벨 출력용 상품명 (선택)**: 라벨 프린터는 `상품명` 열 하나만 읽고 `/` 앞을 첫 줄, 뒤를 둘째 줄로 찍습니다.
상품 이름 열(예: `상품`)과 별도로 라벨용 `상품명` 열이 있으면, 앱에서 상품을 등록할 때 그 열을 **`상품 / 옵션`** 으로 채웁니다
(옵션이 없으면 상품 이름만). 시트 바꾸기 › 열 연결의 "라벨 출력용 상품명"에서 고르며, 상품명과 같은 열이면 채우지 않습니다.
이미 있는 행은 조회 결과의 **수정**으로 저장할 때 맞춰집니다.

| 상품 | 옵션 | 상품명 (라벨용) | 바코드 | 이미지 URL |
|---|---|---|---|---|
| 그린유니언 레인코트 | L 1개 그레이 | 그린유니언 레인코트 / L 1개 그레이 | S0038159167725 | https://… |

기록 탭은 비어 있는 탭을 하나 만들어 두면 첫 전송 때 머리글을 쓰고 아래로 쌓습니다:
`시각 · 종류 · 바코드 · 상품명 · 옵션 · 검수 기준 바코드 · 작업자`

## 7. 배포

- Android: `flutter build appbundle --dart-define=...` → 플레이 콘솔 **내부 테스트** 트랙에 업로드
- iOS: `flutter build ipa --dart-define=...` → TestFlight
- 업로드할 때마다 `pubspec.yaml` 의 `version: 0.1.0+1` 에서 `+` 뒤 숫자를 올리세요.

---

## 구조

```
lib/
  main.dart                 로그인 · 시트 설정 여부로 첫 화면 결정, 앱 열 때 동기화
  config.dart               클라이언트 ID(--dart-define), 권한, 기본 열 이름
  providers.dart            Riverpod 프로바이더
  data/
    auth.dart               google_sign_in 7 래퍼 (토큰은 SDK 가 관리)
    drive_repo.dart         상품 사진을 드라이브 "라벨 스캐너 이미지" 폴더에 올리고 링크 공유
    sheets_repo.dart        Sheets API 호출 (상품 읽기 · 상품 추가 · 기록 추가), 401 이면 토큰 비우고 1회 재시도
    sync.dart               상품 다시 읽기 / 기록 대기열 보내기 / 상품 등록
    db.dart                 drift 테이블 (Products, ScanLogs, Prefs)
    db.g.dart               db.dart 에서 build_runner 로 생성 (직접 고치지 않음)
    settings.dart           설정 키, 시트 주소 → ID 파싱
  ui/
    theme.dart · widgets.dart  색상 · 공통 위젯
    home_shell.dart         하단 탭 (스캔 · 기록 · 설정)
    scan/scan_page.dart     조회 / 검수 전환, 블루투스 스캐너 입력
    scan/scan_controller.dart  스캔 처리 로직 (중복 무시, 검수 판정, 소리·진동)
    scan/scan_feedback.dart 스캔 효과음 · 진동
    scan/viewfinder.dart    카메라 + 스캔 프레임, 백그라운드에서 검은 화면
    scan/register_product_page.dart  시트에 없는 상품 등록
    scan/lookup_card.dart   조회 결과 (사진을 누르면 이미지 넣기/바꾸기)
    scan/product_image.dart 사진 찍기 · 앨범 · URL 로 이미지 넣기
    scan/verify_select_view.dart  검수할 상품 고르기
    scan/verify_panel.dart  검수 일치 / 불일치
    history_page.dart       기록 + 전송 대기
    settings_page.dart      계정 · 시트 · 스캔 설정
    sheet_picker_page.dart  시트 바꾸기
    logout_sheet.dart       로그아웃 확인
    login_page.dart         로그인
assets/sounds/              scan_ok.wav · scan_fail.wav
```

### 디자인과 다른 점
- **시트 바꾸기**: 드라이브 검색 대신 **시트 주소 붙여넣기**. 드라이브 파일 목록을 보려면
  드라이브 권한(구글 심사가 더 까다로운 권한)이 추가로 필요해서 뺐습니다.
- **검수 불일치**: "라벨 다시 스캔"은 기록을 남기지 않고 다시 스캔, "기록하고 넘기기"는 불일치 기록을 남깁니다.
