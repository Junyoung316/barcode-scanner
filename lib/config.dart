/// 빌드할 때 --dart-define 으로 넣는 값들.
///
/// 예)
/// flutter run \
///   --dart-define=WEB_CLIENT_ID=xxxx.apps.googleusercontent.com \
///   --dart-define=IOS_CLIENT_ID=yyyy.apps.googleusercontent.com
class AppConfig {
  /// Google Cloud 의 "웹 애플리케이션" OAuth 클라이언트 ID.
  /// Android 에서는 google_sign_in 이 serverClientId 로 이 값을 꼭 요구한다.
  static const webClientId = String.fromEnvironment('WEB_CLIENT_ID');

  /// Google Cloud 의 "iOS" OAuth 클라이언트 ID.
  /// Info.plist 의 GIDClientID 로 넣었다면 비워 둬도 된다.
  static const iosClientId = String.fromEnvironment('IOS_CLIENT_ID');

  /// 시트 읽기·쓰기 권한. drive 권한은 요청하지 않는다(민감도가 더 높은 권한이라).
  static const scopes = <String>['https://www.googleapis.com/auth/spreadsheets'];

  /// 상품 사진을 올릴 때만 추가로 요청하는 권한: 이 앱이 만든 드라이브 파일만 다룬다.
  /// (드라이브 전체를 읽는 권한이 아니라서 구글 심사가 필요 없는 일반 권한)
  static const driveScopes = <String>['https://www.googleapis.com/auth/drive.file'];

  /// 상품 사진을 올릴 드라이브 폴더 이름 (없으면 앱이 만든다)
  static const driveFolderName = '라벨 스캐너 이미지';

  /// 앱 이름을 바꾸기 전에 쓰던 폴더 이름. 있으면 새 이름으로 바꿔서 계속 쓴다.
  static const legacyDriveFolderNames = <String>['바코드 스캐너 이미지'];

  /// 카메라: 같은 바코드가 이 시간 이상 화면에서 사라졌다가 다시 보여야 새 스캔으로 센다.
  /// (같은 상품을 연달아 검수할 때도 하나씩 세기 위해 '처음 본 시각'이 아닌 '마지막으로 본 시각' 기준)
  static const rescanGap = Duration(milliseconds: 700);

  /// 블루투스 스캐너: 글자 사이가 이보다 길면 이전 입력 조각을 버린다.
  static const hidCharGap = Duration(milliseconds: 1000);

  /// 이 시간 동안 바코드가 하나도 안 보이면 카메라를 끄고 절전 화면을 보여 준다 (배터리 · 발열)
  static const cameraIdleTimeout = Duration(seconds: 60);

  /// 앱으로 돌아올 때 상품 목록을 다시 읽는 최소 간격
  static const productRefreshInterval = Duration(minutes: 10);

  /// 시트로 보낸 기록을 휴대폰에 남겨 두는 기간
  static const keepSyncedLogs = Duration(days: 30);

  /// 상품 시트에서 찾을 기본 열 이름 (라벨 프린터 시트 기준)
  static const defaultColumns = <String, String>{
    'name': '상품명',
    'option': '옵션',
    'barcode': '바코드',
    'image': '이미지 URL',
    // 라벨 프린터가 읽는 열. 상품 등록 때 "상품 / 옵션" 으로 채운다 (상품명 열과 같은 열이면 쓰지 않음)
    'label': '상품명',
  };

  /// 라벨 프린터용 상품명: 프린터가 "/" 앞을 첫 줄, 뒤를 둘째 줄로 찍는다.
  static String labelName(String name, String option) => option.isEmpty ? name : '$name / $option';
}
