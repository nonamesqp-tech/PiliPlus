#!/usr/bin/env bash
# 给 material_ui 打 PiliPlus 需要的补丁（顺序与 lib/scripts/patch.ps1 一致，取 android 分支）。
# 目标目录从 .dart_tool/package_config.json 解析，兼容国内镜像（pub.flutter-io.cn）路径。
set -euo pipefail

REPO_ROOT="${1:-$(pwd)}"
PKG_JSON="$REPO_ROOT/.dart_tool/package_config.json"

if [ ! -f "$PKG_JSON" ]; then
  echo "::error::$PKG_JSON not found — run 'flutter pub get' first"
  exit 1
fi

DIR=$(python3 - "$PKG_JSON" <<'PY'
import json, sys, urllib.parse, os
cfg = json.load(open(sys.argv[1]))
for p in cfg.get("packages", []):
    if p.get("name") == "material_ui":
        uri = p["rootUri"]
        if uri.startswith("file://"):
            uri = urllib.parse.unquote(uri[7:])
        print(os.path.abspath(uri))
        break
PY
)

if [ -z "${DIR:-}" ] || [ ! -d "$DIR" ]; then
  echo "::error::material_ui package dir not resolved"
  exit 1
fi

echo "material_ui: $DIR"
case "$DIR" in
  *material_ui-1.11.1) ;;
  *) echo "::warning::material_ui is not 1.11.1 — 2.2.1's material patches target 1.11.1 and may fail" ;;
esac

PATCHES=(
  modal_barrier_material.patch
  navigation_drawer.patch
  popup_menu.patch
  fab.patch
  text_field.patch
  scaffold.patch
  refresh_indicator.patch
  tabs.patch
  bottom_sheet_android.patch
)

cd "$DIR"
applied=0
skipped=0
for p in "${PATCHES[@]}"; do
  f="$REPO_ROOT/lib/scripts/material/$p"
  if [ ! -f "$f" ]; then
    echo "::error::missing patch file: $f"
    exit 1
  fi
  if git apply --check "$f" 2>/dev/null; then
    git apply "$f"
    echo "applied  $p"
    applied=$((applied + 1))
  elif git apply --reverse --check "$f" 2>/dev/null; then
    echo "skip     $p (already applied)"
    skipped=$((skipped + 1))
  else
    echo "::error::failed $p"
    git apply --check "$f" || true
    exit 1
  fi
done
echo "done: $applied applied, $skipped already applied"
