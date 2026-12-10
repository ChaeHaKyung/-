# Physical Trigger

ArUco 마커를 카메라로 관측하고, 사용자가 **조건 → 실행 동작**을 조합해 물리적 자동화를 만드는 Flutter 프로젝트입니다. 목표 플랫폼은 iOS와 Android입니다.

## 현재 구현 상태

- `DICT_4X4_50` 마커의 사진·실시간 인식과 iPhone 카메라 미리보기
- 조건: 보임, 새로 나타남, 사라짐, 지정 시간 동안 보임, 화면 영역, 이동, 회전, 두 마커 사이 화면상 거리
- 조건 그룹: 그룹마다 `모두 충족` 또는 `하나라도 충족`을 고르고, 하위 그룹을 추가해 조합
- 실행: 로컬 이벤트 기록, 제목·내용·배너·소리를 설정하는 기기 알림, 진동. 배열한 순서대로 실행
- 규칙 생성·수정·삭제와 최근 200건의 이벤트 기록 확인
- 마커 ID 0~49를 앱에서 생성하고 흰 여백을 포함한 PNG로 저장·공유
- 이전 규칙 저장 형식(v1)을 읽어 새 그룹 형식(v2)으로 이어서 사용

외부 휴대폰 카메라·거치형 네트워크 카메라 입력은 아직 연결되지 않았습니다. 화면 거리와 이동 기준은 **화면 너비의 비율(%)**입니다. 카메라 보정이 없는 실제 cm 거리가 아닙니다. 규칙은 현재 `마커 스캔` 화면이 열려 있을 때 평가됩니다. 웹훅·MQTT, 백그라운드 감시, 타이머·카운터 동작은 이후 단계입니다.

Python 파일은 인쇄물과 카메라의 가능성을 검증한 도구입니다. 앱 기능은 `lib/`의 Dart 코드로 개발합니다.

## 폴더

- `lib/models/marker_observation.dart`: 마커 관측값
- `lib/core/rules/`: 조건 그룹 모델, 이벤트 평가, 규칙 로컬 저장
- `lib/core/actions/`: 순서별 실행, 알림, 이벤트 기록 저장
- `lib/features/markers/`: 앱 내 마커 생성과 PNG 공유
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

실기기에서는 앱의 **마커 스캔**을 열고 인쇄한 ID 0·1 마커를 비춰 보세요. 화면 아래에 인식된 ID와 최근 충족된 규칙이 나타납니다. iOS는 첫 실행에서 카메라 권한을 허용해야 합니다. 알림 동작을 처음 실행할 때는 알림 권한도 허용해야 합니다. macOS의 Device Hub로 iPhone 화면을 미러링하는 동안 기본 카메라 앱까지 검게 보이면 Device Hub를 종료하고 기기에서 다시 확인하세요. 시뮬레이터에서는 카메라 영상을 사용할 수 없으므로 실제 종이 인식은 실기기에서 확인해야 합니다.

현재 생성된 Android/iOS 식별자는 `com.example`로 시작하는 임시 값입니다. 배포와 기기 서명 전 팀의 식별자로 바꿉니다. 플랫폼별 설치 상태와 남은 작업은 [개발 기록](docs/development.md)에 정리했습니다.

## 연결 없이 사용하기

설치된 iPhone 앱은 Mac을 분리해도 열 수 있습니다. 다만 스캔·조건 실행은 앱의 **마커 스캔 화면이 열려 있을 때만** 작동합니다. iOS는 일반 앱이 백그라운드에서 카메라를 계속 사용할 수 없으므로, 상시 감시에는 별도의 고정 카메라와 항상 켜져 있는 처리 장치가 필요합니다.

현재 테스트용 앱은 개발용 서명으로 설치합니다. 무료 Personal Team의 프로비저닝 프로필은 보통 7일 뒤 만료되어 재빌드·재설치가 필요합니다. 장기간 팀원에게 배포하려면 TestFlight 또는 정식 배포 경로를 마련해야 합니다.

## 다음 입력 장치 계획

1. `CameraSource` 인터페이스로 카메라 프레임 획득을 검출·규칙 엔진에서 분리합니다.
2. 현재 iPhone 카메라와 같은 Wi-Fi의 다른 휴대폰/거치형 카메라 영상(MJPEG 또는 RTSP)을 입력원으로 선택합니다.
3. 네트워크 끊김·지연·재연결 상태를 화면에 표시하고, 입력원이 멈추면 자동화를 일시 정지합니다.
4. 상시 운용은 휴대폰 앱 대신 Raspberry Pi 또는 소형 PC가 영상과 규칙을 처리하고, 휴대폰은 설정과 알림 확인에 사용합니다.

RTSP·MJPEG 입력과 상시 처리 장치는 현재 미구현입니다.

## 협업

- `main`은 검증된 코드로 유지하고, 기능 브랜치에서 Pull Request로 합칩니다.
- `pubspec.lock`은 함께 관리합니다.
- 비밀번호·API 키·개인 경로·사진·`.venv`는 커밋하지 않습니다.
