import math
import os
import struct
import zlib

out_dir = r"d:\TODOAPP\TaskSync-Pro\assets\branding"
os.makedirs(out_dir, exist_ok=True)
os.makedirs(r"d:\TODOAPP\TaskSync-Pro\assets\icons", exist_ok=True)
os.makedirs(r"d:\TODOAPP\TaskSync-Pro\assets\images", exist_ok=True)


def write_png(path: str, width: int, height: int, pixels: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack("!I", len(data))
            + tag
            + data
            + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    raw = b"".join(
        b"\x00" + bytes(pixels[y * width * 4 : (y + 1) * width * 4])
        for y in range(height)
    )
    ihdr = struct.pack("!IIBBBBB", width, height, 8, 6, 0, 0, 0)
    with open(path, "wb") as f:
        f.write(
            b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", ihdr)
            + chunk(b"IDAT", zlib.compress(raw, 9))
            + chunk(b"IEND", b"")
        )


def dist_seg(px0: float, py0: float, x1: float, y1: float, x2: float, y2: float) -> float:
    vx, vy = x2 - x1, y2 - y1
    wx, wy = px0 - x1, py0 - y1
    t = max(0.0, min(1.0, (wx * vx + wy * vy) / (vx * vx + vy * vy)))
    return math.hypot(px0 - (x1 + t * vx), py0 - (y1 + t * vy))


def make_logo(size: int, bg_rgb: tuple, fg_rgb: tuple, accent_rgb: tuple) -> bytearray:
    px = bytearray(size * size * 4)
    cx, cy = size / 2.0, size / 2.0
    r_outer = size * 0.44
    r_inner = size * 0.34
    for y in range(size):
        for x in range(size):
            idx = (y * size + x) * 4
            dx, dy = x - cx, y - cy
            d = math.hypot(dx, dy)
            ax, ay = abs(dx) / (size * 0.46), abs(dy) / (size * 0.46)
            in_card = (max(ax, ay) <= 1.0) and (
                math.hypot(max(0.0, ax - 0.72), max(0.0, ay - 0.72)) <= 0.28
            )
            if not in_card:
                px[idx : idx + 4] = bytes([0, 0, 0, 0])
                continue
            r, g, b = bg_rgb
            if r_inner <= d <= r_outer:
                angle = math.atan2(dy, dx)
                if not (-0.35 < angle < 0.35):
                    r, g, b = accent_rgb
            nx, ny = dx / size, dy / size
            if (
                min(
                    dist_seg(nx, ny, -0.15, 0.02, -0.04, 0.13),
                    dist_seg(nx, ny, -0.04, 0.13, 0.17, -0.11),
                )
                < 0.042
            ):
                r, g, b = fg_rgb
            px[idx : idx + 4] = bytes([r, g, b, 255])
    return px


write_png(os.path.join(out_dir, "logo_dark.png"), 512, 512, make_logo(512, (15, 23, 42), (255, 255, 255), (13, 148, 136)))
write_png(os.path.join(out_dir, "logo_light.png"), 512, 512, make_logo(512, (248, 250, 252), (15, 23, 42), (13, 148, 136)))
write_png(os.path.join(out_dir, "splash_logo.png"), 512, 512, make_logo(512, (15, 23, 42), (255, 255, 255), (20, 184, 166)))
write_png(os.path.join(out_dir, "ic_launcher_foreground.png"), 432, 432, make_logo(432, (15, 23, 42), (255, 255, 255), (13, 148, 136)))
write_png(os.path.join(out_dir, "ic_notification.png"), 96, 96, make_logo(96, (0, 0, 0), (255, 255, 255), (255, 255, 255)))
write_png(os.path.join(out_dir, "favicon.png"), 64, 64, make_logo(64, (15, 23, 42), (255, 255, 255), (13, 148, 136)))
print("Generated 6 branding PNG assets in", out_dir)
