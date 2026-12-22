# 畫 App 圖示和開場畫面：深藍底、發光的鐵絲、套在上面的黃環，顏色照遊戲裡的樣子。
# 用法（在專案根目錄，要有 Pillow）：python tools/icon/make_icon.py
import math
import pathlib

from PIL import Image, ImageDraw, ImageFilter

OUT = pathlib.Path(__file__).resolve().parents[2] / "features/hud"
SIZE = 1024
SCALE = 2  # 先畫兩倍大再縮，邊緣才平滑
BACKGROUND = (5, 5, 13)


def wire_y(x: float) -> float:
    return 540 - 215 * math.sin((x - 130) / 764 * math.tau)


def stroke(layer: Image.Image, points: list, width: int, color: tuple) -> None:
    draw = ImageDraw.Draw(layer)
    radius = width * SCALE / 2
    for x, y in points:
        cx, cy = x * SCALE, y * SCALE
        draw.ellipse([cx - radius, cy - radius, cx + radius, cy + radius], fill=color)


def glow(canvas: Image.Image, points: list, width: int, color: tuple, blur: int) -> None:
    layer = Image.new("RGBA", canvas.size, color[:3] + (0,))
    stroke(layer, points, width, color)
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur * SCALE)))


def main() -> None:
    side = SIZE * SCALE
    # 中間亮、四周暗的深藍底
    small = Image.new("RGB", (128, 128))
    for x in range(128):
        for y in range(128):
            fade = max(0.0, 1.0 - math.hypot(x - 64, y - 58) / 88)
            small.putpixel((x, y), (int(8 + 34 * fade), int(8 + 30 * fade), int(20 + 72 * fade)))
    canvas = small.resize((side, side), Image.BICUBIC).convert("RGBA")

    wire = [(x / 4, wire_y(x / 4)) for x in range(-160, 4 * SIZE + 160)]
    ring_x = 512.0
    slope = math.atan2(wire_y(ring_x + 1) - wire_y(ring_x - 1), 2)
    center = (ring_x, wire_y(ring_x))
    ring = [(center[0] + 172 * math.cos(math.radians(a / 4)), center[1] + 172 * math.sin(math.radians(a / 4))) for a in range(1440)]
    handle = [(center[0] + t * math.cos(slope + math.pi / 2), center[1] + t * math.sin(slope + math.pi / 2)) for t in range(185, 330)]

    glow(canvas, wire, 78, (255, 92, 40, 210), 26)
    stroke(canvas, wire, 48, (176, 92, 78, 255))
    stroke(canvas, wire, 34, (255, 236, 228, 255))
    stroke(canvas, handle, 64, (44, 46, 60, 255))
    stroke(canvas, handle, 40, (78, 82, 104, 255))
    glow(canvas, ring, 70, (255, 214, 40, 200), 24)
    stroke(canvas, ring, 46, (214, 160, 22, 255))
    stroke(canvas, ring, 28, (255, 238, 120, 255))
    # 鐵絲從環的洞裡穿過：靠右那半段疊在環的上面
    front = [point for point in wire if point[0] > ring_x]
    stroke(canvas, front, 48, (176, 92, 78, 255))
    # 亮的那一層往回多畫一點，蓋掉外框疊出來的接縫
    stroke(canvas, [point for point in wire if point[0] > ring_x - 40], 34, (255, 236, 228, 255))

    # Apple 不收帶透明通道的圖示
    icon = canvas.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
    icon.save(OUT / "app_icon.png")

    rounded = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(rounded).rounded_rectangle([0, 0, SIZE - 1, SIZE - 1], 225, fill=255)
    splash = Image.new("RGB", (1280, 720), BACKGROUND)
    splash.paste(icon.resize((240, 240), Image.LANCZOS), (520, 240), rounded.resize((240, 240), Image.LANCZOS))
    splash.save(OUT / "app_splash.png")


if __name__ == "__main__":
    main()
