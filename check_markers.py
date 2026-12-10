from pathlib import Path
import sys
import cv2

# 실행할 때 사진 파일 경로를 받습니다.
if len(sys.argv) != 2:
    raise SystemExit("사용법: python check_markers.py 사진파일.jpg")

photo_path = Path(sys.argv[1])
image = cv2.imread(str(photo_path))

if image is None:
    raise SystemExit("사진을 열 수 없습니다. JPG/PNG 파일 경로를 확인하세요.")

# 인쇄할 때 사용한 것과 같은 ArUco 사전을 선택합니다.
dictionary = cv2.aruco.getPredefinedDictionary(cv2.aruco.DICT_4X4_50)
detector = cv2.aruco.ArucoDetector(dictionary, cv2.aruco.DetectorParameters())

# 사진에서 마커의 네 꼭짓점과 ID를 찾습니다.
corners, ids, _ = detector.detectMarkers(image)

if ids is None:
    print("인식된 마커가 없습니다.")
else:
    for marker_id, marker_corners in zip(ids.flatten(), corners):
        # 네 꼭짓점의 평균으로 사진 속 중심 좌표를 계산합니다.
        center = marker_corners[0].mean(axis=0)
        print(f"ID {marker_id}: 중심 ({center[0]:.1f}, {center[1]:.1f}) 픽셀")

    # 인식된 마커에 테두리와 ID를 그려 결과 사진을 저장합니다.
    cv2.aruco.drawDetectedMarkers(image, corners, ids)
    output_path = Path("detected_markers.jpg")
    cv2.imwrite(str(output_path), image)
    print(f"결과 사진: {output_path.resolve()}")