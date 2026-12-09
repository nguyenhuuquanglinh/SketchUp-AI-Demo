#!/usr/bin/env bash
# check-commits.sh — B6 của /lam-chuc-nang: kiểm tra commit trên nhánh trước khi push / mở PR.
#
# Dùng:   bash .claude/skills/lam-chuc-nang/scripts/check-commits.sh [--base <ref>] [--pr-body <file>]
#   --base     mốc so sánh, mặc định origin/main (kiểm các commit <base>..HEAD)
#   --pr-body  file mô tả PR sắp gửi — kiểm luôn cả nó
#
# Quy tắc (CLAUDE.md): tác giả duy nhất nguyenhuuquanglinh; không dòng Co-Authored-By;
# không dòng "Generated with Claude Code" trong commit lẫn mô tả PR.
# Exit code: 0 = sạch, 1 = có vi phạm (in từng commit vi phạm), 2 = sai cách gọi.

set -u
AUTHOR="nguyenhuuquanglinh"
BASE="origin/main"
BODY=""

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --base) BASE="$2"; shift 2 ;;
    --pr-body) BODY="$2"; shift 2 ;;
    *) echo "Tham số lạ: $1"; exit 2 ;;
  esac
done

git rev-parse --verify --quiet "$BASE" >/dev/null || { echo "✗ Không thấy mốc $BASE"; exit 2; }

BAD=0
COUNT=0
for C in $(git rev-list "$BASE..HEAD"); do
  COUNT=$((COUNT+1))
  SUBJ=$(git log -1 --format='%h %s' "$C")
  AN=$(git log -1 --format='%an' "$C")
  CN=$(git log -1 --format='%cn' "$C")
  MSG=$(git log -1 --format='%B' "$C")
  [ "$AN" = "$AUTHOR" ] || { echo "✗ $SUBJ — tác giả '$AN'"; BAD=1; }
  [ "$CN" = "$AUTHOR" ] || { echo "✗ $SUBJ — committer '$CN'"; BAD=1; }
  printf '%s' "$MSG" | grep -qi '^co-authored-by:' && { echo "✗ $SUBJ — có dòng Co-Authored-By"; BAD=1; }
  printf '%s' "$MSG" | grep -qi 'generated with.*claude' && { echo "✗ $SUBJ — có dòng 'Generated with Claude Code'"; BAD=1; }
done

if [ -n "$BODY" ]; then
  if [ ! -f "$BODY" ]; then echo "✗ Không thấy file mô tả PR: $BODY"; BAD=1
  elif grep -Eqi 'generated with.*claude|co-authored-by:' "$BODY"; then
    echo "✗ Mô tả PR ($BODY) có dòng attribution — xoá đi"; BAD=1
  fi
fi

[ "$COUNT" -eq 0 ] && echo "! Không có commit nào trong $BASE..HEAD"
if [ "$BAD" -eq 0 ]; then
  echo "✓ $COUNT commit trong $BASE..HEAD đều đúng quy tắc tác giả${BODY:+; mô tả PR sạch}"
  exit 0
fi
echo "-- Cách sửa (chỉ khi nhánh CHƯA push): xem references/xu-ly-su-co.md mục 'Commit sai tác giả / có co-author'"
exit 1
