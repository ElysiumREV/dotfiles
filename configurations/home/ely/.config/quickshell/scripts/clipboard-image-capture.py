#!/usr/bin/env python3
"""Bounded, line-framed image capture for `wl-paste --type image --watch`.

Saves copied images to $XDG_RUNTIME_DIR/quickshell-clipboard/ (tmpfs in RAM,
cleared automatically on reboot) and prints one JSON line per clipboard change.
"""

import hashlib
import json
import os
import struct
import subprocess
import sys
import tempfile

MAX_BYTES = 15 * 1024 * 1024  # 15 MiB per image
PASSWORD_HINT = "x-kde-passwordManagerHint"


def offered_types():
    try:
        result = subprocess.run(
            ["wl-paste", "--list-types"],
            capture_output=True,
            text=True,
            timeout=1,
        )
        return result.stdout.split()
    except (OSError, subprocess.SubprocessError):
        return []


def read_stdin():
    data = bytearray()
    oversized = False
    while True:
        chunk = sys.stdin.buffer.read(65536)
        if not chunk:
            break
        if not oversized:
            if len(data) + len(chunk) > MAX_BYTES:
                data.clear()
                oversized = True
            else:
                data.extend(chunk)
    return bytes(data), oversized


def detect_format(data: bytes):
    if len(data) >= 24 and data[:8] == b"\x89PNG\r\n\x1a\n":
        w, h = struct.unpack(">II", data[16:24])
        return "image/png", "png", w, h
    if len(data) >= 3 and data[:3] == b"\xff\xd8\xff":
        w, h = parse_jpeg_size(data)
        return "image/jpeg", "jpg", w, h
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        w, h = parse_webp_size(data)
        return "image/webp", "webp", w, h
    if len(data) >= 10 and data[:6] in (b"GIF87a", b"GIF89a"):
        w, h = struct.unpack("<HH", data[6:10])
        return "image/gif", "gif", w, h
    if len(data) >= 26 and data[:2] == b"BM":
        w, h = struct.unpack("<ii", data[18:26])
        return "image/bmp", "bmp", abs(w), abs(h)
    return None, None, 0, 0


def parse_jpeg_size(data: bytes):
    i = 2
    n = len(data)
    while i + 9 < n:
        if data[i] != 0xFF:
            i += 1
            continue
        while i < n and data[i] == 0xFF:
            i += 1
        if i >= n:
            break
        marker = data[i]
        i += 1
        if marker in (0xD8, 0xD9, 0x01) or (0xD0 <= marker <= 0xD7):
            continue
        if i + 2 > n:
            break
        seg_len = struct.unpack(">H", data[i:i + 2])[0]
        if seg_len < 2 or i + seg_len > n:
            break
        if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
            if i + 7 <= n:
                h, w = struct.unpack(">HH", data[i + 3:i + 7])
                return w, h
            break
        i += seg_len
    return 0, 0


def parse_webp_size(data: bytes):
    if len(data) < 30:
        return 0, 0
    chunk = data[12:16]
    if chunk == b"VP8X" and len(data) >= 30:
        w = 1 + int.from_bytes(data[24:27], "little")
        h = 1 + int.from_bytes(data[27:30], "little")
        return w, h
    if chunk == b"VP8 " and len(data) >= 30:
        w, h = struct.unpack("<HH", data[26:30])
        return w & 0x3FFF, h & 0x3FFF
    if chunk == b"VP8L" and len(data) >= 25:
        bits = struct.unpack("<I", data[21:25])[0]
        w = (bits & 0x3FFF) + 1
        h = ((bits >> 14) & 0x3FFF) + 1
        return w, h
    return 0, 0


def storage_dir():
    base = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()
    path = os.path.join(base, f"quickshell-clipboard-{os.getuid()}")
    os.makedirs(path, mode=0o700, exist_ok=True)
    return path


def main():
    secret = PASSWORD_HINT in offered_types()
    data, oversized = read_stdin()

    if secret:
        print(json.dumps({"ignored": "secret"}), flush=True)
        return
    if oversized or not data:
        print(json.dumps({"ignored": "oversized" if oversized else "empty"}), flush=True)
        return

    mime, ext, width, height = detect_format(data)
    if not mime:
        print(json.dumps({"ignored": "unsupported"}), flush=True)
        return

    digest = hashlib.sha256(data).hexdigest()[:24]
    out_dir = storage_dir()
    out_path = os.path.join(out_dir, f"{digest}.{ext}")

    if not os.path.exists(out_path):
        fd, tmp_path = tempfile.mkstemp(prefix=".clip-", suffix=f".{ext}", dir=out_dir)
        try:
            os.fchmod(fd, 0o600)
            with os.fdopen(fd, "wb") as f:
                f.write(data)
            os.replace(tmp_path, out_path)
        except OSError:
            try:
                os.unlink(tmp_path)
            except OSError:
                pass
            print(json.dumps({"ignored": "io-error"}), flush=True)
            return

    print(
        json.dumps(
            {
                "kind": "image",
                "hash": digest,
                "path": out_path,
                "mime": mime,
                "size": len(data),
                "width": width,
                "height": height,
            },
            ensure_ascii=True,
        ),
        flush=True,
    )


if __name__ == "__main__":
    main()
