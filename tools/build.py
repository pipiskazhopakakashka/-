#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Собирает AimHub.lua (single-file) из src/core.lua + assets/png/*.png
(base64-таблица IMAGES встраивается в начало файла).

Usage: python3 tools/build.py
"""
import base64
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PNG_DIR = os.path.join(ROOT, "assets", "png")
CORE = os.path.join(ROOT, "src", "core.lua")
OUT = os.path.join(ROOT, "AimHub.lua")

# порядок важен только для читаемости файла
NAMES = [
    "logo",
    "icon-aim",
    "icon-easing",
    "icon-esp",
    "icon-visuals",
    "icon-shizo",
    "icon-target",
    "icon-settings",
    "icon-close",
    "icon-minimize",
    "bg-pattern",
]


def main():
    if not os.path.isdir(PNG_DIR):
        print("ERR: assets/png не найден. Сначала: node tools/svg2png.js")
        return 1

    entries = []
    for name in NAMES:
        p = os.path.join(PNG_DIR, name + ".png")
        if not os.path.isfile(p):
            print("ERR: нет файла", p)
            return 1
        with open(p, "rb") as f:
            b64 = base64.b64encode(f.read()).decode("ascii")
        entries.append('\t["%s"] = "%s",' % (name, b64))

    with open(CORE, "r", encoding="utf-8") as f:
        core = f.read()

    header = (
        "--[[============================================================================\n"
        "\tAIMHUB v1.0.0 — собранный single-file скрипт (src/core.lua + assets).\n"
        "\tПересборка: node tools/svg2png.js && python3 tools/build.py\n"
        "\tЗапуск: loadstring(game:HttpGet(\"https://raw.githubusercontent.com/"
        "pipiskazhopakakashka/-/main/AimHub.lua\"))()\n"
        "==============================================================================]]\n\n"
    )

    images = "IMAGES = {\n" + "\n".join(entries) + "\n}\n\n"

    with open(OUT, "w", encoding="utf-8") as f:
        f.write(header + images + core)

    size = os.path.getsize(OUT)
    print("OK: %s (%d bytes, %d images)" % (OUT, size, len(entries)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
