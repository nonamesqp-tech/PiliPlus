#!/usr/bin/env bash
# 给 Flutter SDK 打 PiliPlus 需要的补丁（顺序与 lib/scripts/patch.ps1 一致，取 android 分支）。
# 幂等：已打过的补丁会跳过，可以安全地用缓存过的 FLUTTER_ROOT 重跑。
set -euo pipefail

REPO_ROOT="${1:-$(pwd)}"
FLUTTER_ROOT="${FLUTTER_ROOT:-$(cd "$(dirname "$(command -v flutter)")/.." && pwd)}"

PATCHES=(
  modal_barrier.patch
  text_selection.patch
  mouse_cursor.patch
  image_anim.patch
  layout_builder.patch
  navigation_drawer.patch
  popup_menu.patch
  fab.patch
  null_safety_for_selectable_region.patch
  selectable_region.patch
  editable_text.patch
  text_field.patch
  scroll_position.patch
  scrollable.patch
  scrollable_gesture.patch
  draggable_scrollable_sheet.patch
  scaffold.patch
  text.patch
  text_painter.patch
  sliver.patch
  refresh_indicator.patch
  double_tap_gesture.patch
  media_query.patch
  bottom_sheet_android.patch
  # 名字带 ios，实际改 widgets/routes.dart + material/scaffold.dart + cupertino/route.dart，
  # material_ui 1.11.1 的 LocalHistoryEntry(popGestureEnabled:) 依赖它，Android 构建同样必须。
  bottom_sheet_ios_flutter.patch
  scroll_view.patch
  navigator.patch
)

cd "$FLUTTER_ROOT"
echo "flutter root: $(pwd)  ($(git describe --tags --always 2>/dev/null || echo unknown))"

applied=0
skipped=0
for p in "${PATCHES[@]}"; do
  f="$REPO_ROOT/lib/scripts/$p"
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
