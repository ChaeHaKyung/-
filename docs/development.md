# 개발 기록

## 2026-12-09: Phase 0 및 규칙 엔진 시작

- macOS에서 Git 2.56.0, Xcode 27.2 확인
- Flutter 3.50.2 stable, Dart 3.14.2 설치
- `flutter create --empty --platforms=android,ios --project-name=physical_trigger` 실행
- 기존 Python 검증 파일과 마커 관측 Dart 모델 유지
- `flutter analyze`: 오류 없음
- 이벤트 엔진 테스트 2개 통과: `AND`/`OR`, 연속 프레임 중복 방지, 짧은 누락 완충
- iOS/Android 앱 실행은 아직 확인하지 않음

## 남은 환경 작업

- macOS 터미널/VS Code에서 Flutter SDK 경로 연결
- Android SDK와 에뮬레이터/실기기 준비 (Windows 개발자 포함)
- GitHub 저장소의 공개/비공개 상태와 공동 작업자 확정

## 다음 제품 작업

1. 사용자가 규칙을 추가·편집할 수 있는 최소 화면을 함께 결정
2. 규칙 저장/불러오기와 앱 내부 이벤트 기록 구현
3. 모바일 카메라 프레임과 ArUco 인식 연동
4. 인식 결과를 이벤트 엔진에 연결하고 실제 기기에서 검증

현재 이벤트 엔진은 인식 여부 조건과 이벤트 생성까지만 구현합니다. `recordEvent`는 규칙에 담을 수 있지만 실행기와 저장소는 아직 없습니다.

## 2026-12-10: 규칙 화면과 로컬 저장

- iPhone 18 Pro 시뮬레이터에서 규칙 목록·편집 화면 실행 확인
- 제목과 입력 항목의 왼쪽 정렬을 맞추고, 마커 ID 입력 창의 컨트롤러 수명 오류 수정
- 규칙 생성·수정·활성화 전환과 `SharedPreferencesAsync` 기반 로컬 저장 연결
- 위젯 테스트 3개와 이벤트 엔진 테스트 2개 통과, `flutter analyze` 오류 없음
- CocoaPods 설치 후 iOS 플러그인을 포함한 앱 빌드·실행 확인
- 현재 `shared_preferences_foundation` 2.6.x의 네이티브 빌드 훅이 이 환경에서 실패해 2.5.7로 고정

## 다음 제품 작업 (갱신)

1. 모바일 카메라 프레임에서 ArUco ID를 실시간 인식하고 현재 관측값 표시
2. 관측값을 이벤트 엔진에 연결해 규칙 충족 이벤트 생성
3. 이벤트 기록 화면과 실행 동작 선택 기능 추가
4. IoT 기기 연동 방식과 권한·실패 처리 설계

현재 앱의 `이벤트 기록`은 규칙에 표시되는 실행 동작 이름이며, 실제 이벤트 기록 저장·기기 제어는 아직 연결되지 않았습니다.

## 2026-12-10: 모바일 카메라와 ArUco 인식

- Flutter `camera` 프레임을 YUV/BGRA 회색조로 변환하고 `opencv_dart`의 `DICT_4X4_50` 검출기에 연결
- 인식된 마커 ID를 `EventEngine`에 전달해 충족된 규칙의 이름과 횟수를 스캔 화면에 표시
- iOS 카메라 사용 설명과 Android 카메라 권한 추가
- Apple Silicon iPhone 18 Pro 시뮬레이터에서 앱 빌드·실행 성공
- 같은 사전의 ID 0 합성 마커를 네이티브 OpenCV가 인식하는 iOS 통합 테스트 통과
- iOS 규칙 생성 통합 테스트 통과, 순수 Dart YUV/BGRA 픽셀 변환 검사 통과, `flutter analyze` 오류 없음
- 일반 `flutter test`는 현재 macOS용 OpenCV 빌드 훅이 시스템 Xcode 선택 경로를 읽지 못해 실행 전 실패함. 기존 규칙 테스트는 카메라 패키지 추가 전에 통과했음
- 실물 종이와 실기기 카메라의 전체 흐름, Android 빌드는 아직 검증하지 않음

다음 작업은 실기기에서 ID 0·1 인식과 규칙 충족을 확인하고, 이벤트 기록을 실제로 저장하는 것입니다.

## 2026-12-10: iPhone용 빌드 확인

- Xcode에서 실행한 Flutter 네이티브 빌드가 Homebrew CMake를 찾도록 빌드 스크립트의 PATH 보완
- 이전 통합 테스트의 임시 빌드 대상이 남아 있으면 `flutter build ios --debug --no-codesign`으로 일반 앱 대상 설정 재생성
- iPhone용 서명 없는 디버그 앱 빌드 성공. 실제 iPhone 설치와 종이 마커 인식은 아직 확인하지 않음
