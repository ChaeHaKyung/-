from pathlib import Path
import cv2

# 앱의 인식 설정과 반드시 같은 ArUco 사전을 사용합니다.
dictionary = cv2.aruco.getPredefinedDictionary(cv2.aruco.DICT_4X4_50)

# SVG의 좌표 단위는 mm입니다. A4 용지 안에 두 마커를 배치합니다.
parts = [
    '<svg xmlns="http://www.w3.org/2000/svg" '
    'width="210mm" height="297mm" viewBox="0 0 210 297">',
    '<rect width="210" height="297" fill="white"/>',
]

marker_size_mm = 50
cell_size_mm = marker_size_mm / 6  # 4×4 데이터 + 바깥쪽 검은 테두리 1칸씩

for marker_id, left_mm in [(0, 30), (1, 130)]:
    # 600×600 픽셀 마커를 생성하고 6×6 칸의 색을 읽습니다.
    marker = cv2.aruco.generateImageMarker(dictionary, marker_id, 600)
    top_mm = 40

    for row in range(6):
        for col in range(6):
            pixel = marker[row * 100 + 50, col * 100 + 50]
            if pixel < 128:  # 검은 칸만 SVG 사각형으로 그립니다.
                x = left_mm + col * cell_size_mm
                y = top_mm + row * cell_size_mm
                parts.append(
                    f'<rect x="{x:.6f}" y="{y:.6f}" '
                    f'width="{cell_size_mm:.6f}" '
                    f'height="{cell_size_mm:.6f}" fill="black"/>'
                )

    parts.append(
        f'<text x="{left_mm + 25}" y="100" text-anchor="middle" '
        f'font-size="5">ID {marker_id}</text>'
    )

parts.append("</svg>")

output = Path("aruco_markers_A4.svg")
output.write_text("\n".join(parts), encoding="utf-8")
print(f"생성 완료: {output.resolve()}")