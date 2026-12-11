#!/usr/bin/env python3
"""根据 docs/features.json 生成 README 的特性段落和 Release 说明。

用法：
    python3 scripts/gen_readme.py            # 写回 README.md 与 docs/release-notes.md
    python3 scripts/gen_readme.py --check     # 只检查是否已同步（CI 用，未同步则退出码 1）

README 里需要有这两个标记行，脚本只替换它们之间的内容：
    <!-- FEATURES:START -->
    <!-- FEATURES:END -->
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FEATURES = ROOT / "docs" / "features.json"
README = ROOT / "README.md"
NOTES = ROOT / "docs" / "release-notes.md"
BASE = ROOT / "docs" / "upstream-base.txt"
PUBSPEC = ROOT / "pubspec.yaml"

START = "<!-- FEATURES:START -->"
END = "<!-- FEATURES:END -->"


def app_version() -> str:
    for line in PUBSPEC.read_text(encoding="utf-8").splitlines():
        if line.startswith("version:"):
            return line.split(":", 1)[1].strip().split("+")[0]
    return "0.0.0"


def upstream_base() -> str:
    if BASE.exists():
        return BASE.read_text(encoding="utf-8").strip()
    return app_version()


def load() -> dict:
    return json.loads(FEATURES.read_text(encoding="utf-8"))


def img(path: str) -> str:
    return f"docs/{path}"


def render_overview(features: list[dict]) -> str:
    rows = ["| 功能 | 说明 |", "|---|---|"]
    for f in features:
        rows.append(f"| **{f['title']}** | {f['summary']} |")
    return "\n".join(rows)


def render_feature(f: dict) -> str:
    out: list[str] = [f"### {f['title']}", "", f["summary"], ""]

    images = f.get("images") or []
    captions = f.get("captions") or []
    if images:
        if len(images) == 1:
            out.append(f'<p align="center"><img src="{img(images[0])}" width="320"></p>')
            if captions:
                out.append(f'<p align="center"><sub>{captions[0]}</sub></p>')
        else:
            cells = "".join(
                f'<td align="center"><img src="{img(i)}" width="300"><br>'
                f'<sub>{captions[n] if n < len(captions) else ""}</sub></td>'
                for n, i in enumerate(images)
            )
            out.append(f'<table><tr>{cells}</tr></table>')
        out.append("")

    for line in f.get("detail", []):
        out.append(f"- {line}")
    out.append("")
    return "\n".join(out)


def render_section(data: dict) -> str:
    features = data["features"]
    parts = [
        START,
        "",
        "## 改版特性",
        "",
        render_overview(features),
        "",
    ]
    for f in features:
        parts.append(render_feature(f))
    parts.append(
        f"*（本段由 `scripts/gen_readme.py` 生成，最近更新基于上游 `{upstream_base()}`。）*"
    )
    parts.append("")
    parts.append(END)
    return "\n".join(parts)


def render_notes(data: dict) -> str:
    v = app_version()
    base = upstream_base()
    features = data["features"]
    parts = [
        f"基于上游 **{base}** 的定制版。仓库分支 `custom/{v}`，源码与构建脚本都在仓库里。",
        "",
        "## 相对原版新增",
        "",
        render_overview(features),
        "",
    ]
    for f in features:
        parts.append(f"### {f['title']}")
        parts.append("")
        for line in f.get("detail", []):
            parts.append(f"- {line}")
        parts.append("")
    parts += [
        "## 装哪个",
        "",
        "| 文件 | 包名 | 说明 |",
        "|---|---|---|",
        f"| `PiliPlus-custom-{v}-arm64.apk` | `com.example.piliplus` | 主改版。签名与官方包不同，**需先卸载官方版** |",
        f"| `PiliPlus-custom-{v}-alt-arm64.apk` | `com.example.piliplus.alt` | 换包名 + 换签名，可与官方版/主改版**共存** |",
        "",
        "均为 arm64-v8a，SHA-256 见 `SHA256SUMS.txt`。",
        "",
        "## 自己编",
        "",
        "见 [CUSTOM.md](https://github.com/nonamesqp-tech/PiliPlus/blob/"
        f"custom/{v}/CUSTOM.md)。CI 会跑同一套 `scripts/apply-sdk-patches.sh` 与 "
        "`scripts/apply-material-patches.sh`。",
        "",
        f"原版功能与已知问题请参考[上游](https://github.com/bggRGjQaUbCoE/PiliPlus)；"
        "本改版只在上游基础上新增，未删改原版入口。",
        "",
    ]
    return "\n".join(parts)


def main() -> int:
    check = "--check" in sys.argv
    data = load()
    section = render_section(data)
    notes = render_notes(data)

    readme = README.read_text(encoding="utf-8")
    if START not in readme or END not in readme:
        print(f"::error::README.md 缺少 {START} / {END} 标记", file=sys.stderr)
        return 2
    new_readme = re.sub(
        re.escape(START) + r".*?" + re.escape(END), section, readme, flags=re.S
    )

    changed: list[str] = []
    if new_readme != readme:
        changed.append("README.md")
        if not check:
            README.write_text(new_readme, encoding="utf-8")
    if not NOTES.exists() or NOTES.read_text(encoding="utf-8") != notes:
        changed.append("docs/release-notes.md")
        if not check:
            NOTES.write_text(notes, encoding="utf-8")

    if check and changed:
        print(f"::error::文档未同步：{', '.join(changed)} —— 跑 python3 scripts/gen_readme.py")
        return 1

    print(("已更新：" if changed else "无需更新：") + (", ".join(changed) or "全部一致"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
