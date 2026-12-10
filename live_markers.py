import cv2

# 인쇄한 마커와 같은 ArUco 사전을 사용합니다.
dictionary = cv2.aruco.getPredefinedDictionary(cv2.aruco.DICT_4X4_50)
detector = cv2.aruco.ArucoDetector(dictionary, cv2.aruco.DetectorParameters())

camera = cv2.VideoCapture(0, cv2.CAP_AVFOUNDATION)
if not camera.isOpened():
    raise SystemExit("카메라를 열 수 없습니다.")

# 미리보기 창을 만들고 보기 편한 크기로 설정합니다.
cv2.namedWindow("ArUco Live", cv2.WINDOW_NORMAL)
cv2.resizeWindow("ArUco Live", 960, 540)

print("카메라 창에서 마커를 보여 주세요. 종료하려면 창을 클릭한 뒤 Q를 누르세요.")

try:
    while True:
        ok, frame = camera.read()
        if not ok:
            print("카메라 프레임을 읽지 못했습니다.")
            break

        # 현재 프레임에서 마커의 네 꼭짓점과 ID를 검출합니다.
        corners, ids, _ = detector.detectMarkers(frame)

        if ids is not None:
            # 검출한 마커의 테두리와 ID를 카메라 영상 위에 그립니다.
            cv2.aruco.drawDetectedMarkers(frame, corners, ids)
            visible_ids = sorted(ids.flatten().tolist())
            status = f"IDs: {visible_ids}"
            color = (0, 255, 0)  # 초록색
        else:
            status = "No markers"
            color = (0, 0, 255)  # 빨간색

        cv2.putText(
            frame,
            status,
            (30, 50),
            cv2.FONT_HERSHEY_SIMPLEX,
            1,
            color,
            2,
        )

        # 처리한 영상을 창에 표시합니다.
        cv2.imshow("ArUco Live", frame)

        # 창에 초점이 있을 때 Q 또는 Esc를 누르면 종료합니다.
        key = cv2.waitKey(1) & 0xFF
        if key == ord("q") or key == 27:
            break
finally:
    # 종료할 때 카메라와 창을 정리합니다.
    camera.release()
    cv2.destroyAllWindows()