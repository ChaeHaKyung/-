# Physical Trigger

ArUco 마커를 카메라로 관측하고, 사용자가 **조건 → 실행 동작**을 조합해 물리적 자동화를 만드는 Flutter 프로젝트입니다. 목표 플랫폼은 iOS와 Android입니다.

## 현재 구현 상태

- `DICT_4X4_50` 마커 ID 0·1의 사진 및 실시간 인식: Python 실험으로 확인
- Flutter iOS·Android 기본 프로젝트 생성
- 사용자 규칙 데이터 모델: 여러 조건의 `모두/하나라도` 결합, 여러 실행 동작을 담을 수 있는 구조
- 이벤트 엔진: 조건이 처음 충족될 때 이벤트 1회 생성, 짧은 인식 누락(기본 350ms) 완충
- Flutter 규칙 목록·편집 화면: 이름, 마커 ID, 모두/하나라도 결합, 활성화 전환 구현
- 규칙 로컬 저장: 앱을 다시 열어도 생성·수정한 규칙이 유지됨
- 모바일 카메라 미리보기와 ArUco `DICT_4X4_50` 인식, 규칙 엔진 연결 구현
- 실제 이벤트 기록 저장·IoT 기기 실행: 아직 구현 전

Python 파일은 인쇄물과 카메라의 가능성을 검증한 도구입니다. 앱 기능은 `lib/`의 Dart 코드로 개발합니다.

## 폴더

- `lib/models/marker_observation.dart`: 마커 관측값
- `lib/core/rules/`: 규칙 모델, 이벤트 평가, 로컬 저장
- `test/core/rules/`, `test/features/`: 이벤트 엔진·규칙 화면·픽셀 변환 테스트
- `integration_test/`: iPhone 시뮬레이터의 규칙 생성·ArUco 네이티브 검출 테스트
- `make_markers.py`, `check_markers.py`, `live_markers.py`: Python 검증 도구
- `aruco_markers_A4.svg`: 인쇄용 마커 시트

## 팀원 다운로드 및 실행

Flutter **3.50.2 stable / Dart 3.14.2**를 기준으로 합니다. GitHub에서 ZIP으로 내려받거나 아래처럼 복제하면 전체 소스와 인쇄용 마커 시트를 받을 수 있습니다.

```bash
git clone https://github.com/ChaeHaKyung/-.git physical-trigger
cd physical-trigger
flutter pub get
flutter devices
flutter run -d <기기 ID>
```

`flutter analyze`로 정적 검사를 할 수 있습니다. 네이티브 OpenCV를 처음 빌드할 때는 시간이 걸립니다. macOS에서 iOS 앱을 빌드하려면 Xcode와 CMake가 필요합니다(`brew install cmake`). Xcode에서 직접 열기 전 `flutter pub get` 또는 `flutter build ios --debug --no-codesign`으로 Flutter의 로컬 설정을 생성하세요. 실제 iPhone 설치에는 Xcode 서명 팀 설정과 기기의 개발자 모드가 필요합니다.

실기기에서는 앱의 **마커 스캔**을 열고 인쇄한 ID 0·1 마커를 비춰 보세요. 화면 아래에 인식된 ID와 최근 충족된 규칙이 나타납니다. iOS는 첫 실행에서 카메라 권한을 허용해야 합니다. 시뮬레이터에서는 카메라 영상을 사용할 수 없으므로 실제 종이 인식은 실기기에서 확인해야 합니다.

현재 생성된 Android/iOS 식별자는 `com.example`로 시작하는 임시 값입니다. 배포와 기기 서명 전 팀의 식별자로 바꿉니다. 플랫폼별 설치 상태와 남은 작업은 [개발 기록](docs/development.md)에 정리했습니다.

## 협업

- `main`은 검증된 코드로 유지하고, 기능 브랜치에서 Pull Request로 합칩니다.
- `pubspec.lock`은 함께 관리합니다.
- 비밀번호·API 키·개인 경로·사진·`.venv`는 커밋하지 않습니다.
