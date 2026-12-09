#!/usr/bin/env bash
# preflight.sh — B0 của /lam-chuc-nang: kiểm tra điều kiện trước khi làm một user story
# và cho biết nên BẮT ĐẦU mới, TIẾP TỤC việc đang dở, hay DỪNG.
#
# Dùng:   bash .claude/skills/lam-chuc-nang/scripts/preflight.sh <US-id> [--tasks <file>] [--spec <file>]
# Ví dụ:  bash .claude/skills/lam-chuc-nang/scripts/preflight.sh US-1
#
# Kết quả cuối (dòng "TRẠNG THÁI:"):
#   BẮT ĐẦU   — đủ điều kiện, chưa có nhánh cho story → làm từ B1
#   TIẾP TỤC  — đã có nhánh feature/<us>-* → checkout nhánh đó, làm tiếp việc chưa [x]
#   DỪNG      — có lỗi chặn (xem các dòng ✗)
# Exit code: 0 = BẮT ĐẦU/TIẾP TỤC, 1 = DỪNG, 2 = sai cách gọi.
# Không sửa gì trong repo (chỉ đọc; riêng `git fetch` để biết nhánh trên remote).

set -u

usage() { sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; }

[ $# -ge 1 ] || { usage; exit 2; }
case "$1" in -h|--help) usage; exit 0 ;; esac

US_RAW="$1"; shift
TASKS="docs-AI/specs/giai-doan-2/tasks.md"
SPEC="docs-AI/specs/giai-doan-2/spec.md"
SPLIT_THRESHOLD=8
REPO_OWNER="nguyenhuuquanglinh"

while [ $# -gt 0 ]; do
  case "$1" in
    --tasks) TASKS="$2"; shift 2 ;;
    --spec)  SPEC="$2";  shift 2 ;;
    *) echo "Tham số lạ: $1"; usage; exit 2 ;;
  esac
done

# Chuẩn hoá mã story: "us-1", "US1", "US-1" → số 1, nhãn US-1, tiền tố nhánh us-1
NUM=$(printf '%s' "$US_RAW" | sed -E 's/^[Uu][Ss]-?//')
if ! printf '%s' "$NUM" | grep -Eq '^[0-9]+$'; then
  echo "✗ Mã story không hợp lệ: '$US_RAW' (cần dạng US-1)"; exit 2
fi
US="US-$NUM"; BR_PREFIX="feature/us-$NUM-"
TAG_RE="\[US-?$NUM\]"

BLOCK=0
ok()   { echo "✓ $*"; }
warn() { echo "! $*"; }
fail() { echo "✗ $*"; BLOCK=1; }

echo "== preflight $US =="
MAIN_REF=origin/main

# 1. tasks.md và các việc của story
if [ ! -f "$TASKS" ]; then
  fail "Chưa có $TASKS — chạy phần A trước: tdx-dev:dev-plan → tdx-pm:pm-tasks → tdx-pm:pm-analyze"
  TOTAL=0; DONE=0
else
  TOTAL=$(grep -Ec "^[[:space:]]*- \[[ xX]\].*$TAG_RE" "$TASKS" || true)
  DONE=$(grep -Ec "^[[:space:]]*- \[[xX]\].*$TAG_RE" "$TASKS" || true)
  if [ "$TOTAL" -eq 0 ]; then
    fail "$TASKS không có việc nào gắn [$US]"
  else
    ok "$TOTAL việc của $US trong tasks.md, đã xong $DONE"
    [ "$TOTAL" -gt "$SPLIT_THRESHOLD" ] && warn "Story có $TOTAL việc (> $SPLIT_THRESHOLD) — cân nhắc tách story trước khi làm"
    NEXT=$(grep -E "^[[:space:]]*- \[ \].*$TAG_RE" "$TASKS" | head -1 | sed -E 's/^[[:space:]]*//')
    [ -n "$NEXT" ] && echo "  Việc chưa xong đầu tiên: $NEXT"
  fi
fi

# 2. spec còn điểm chưa rõ?
if [ -f "$SPEC" ]; then
  N=$(grep -c "NEEDS CLARIFICATION" "$SPEC" || true)
  if [ "$N" -gt 0 ]; then
    warn "spec còn $N chỗ [NEEDS CLARIFICATION] — kiểm tra xem có thuộc $US không:"
    grep -n "NEEDS CLARIFICATION" "$SPEC" | head -5 | sed 's/^/    /'
  else
    ok "spec không còn [NEEDS CLARIFICATION]"
  fi
else
  fail "Không thấy spec: $SPEC"
fi

# 3. git: working tree, nhánh hiện tại, nhánh của story
if ! git rev-parse --git-dir >/dev/null 2>&1; then
  fail "Không phải git repo"; echo "TRẠNG THÁI: DỪNG"; exit 1
fi
DIRTY=$(git status --porcelain)
if [ -n "$DIRTY" ]; then
  fail "Working tree chưa sạch:"; echo "$DIRTY" | head -10 | sed 's/^/    /'
else
  ok "Working tree sạch"
fi
CUR=$(git branch --show-current)
echo "  Nhánh hiện tại: ${CUR:-(detached)}"

git fetch --quiet origin 2>/dev/null || warn "Không fetch được origin (mạng?) — chỉ xét nhánh local"
git rev-parse --verify --quiet origin/main >/dev/null || MAIN_REF=main
STORY_BRANCH=$( { git for-each-ref --format='%(refname:short)' "refs/heads/$BR_PREFIX*";
                  git for-each-ref --format='%(refname:short)' "refs/remotes/origin/$BR_PREFIX*" | sed 's#^origin/##'; } | sort -u | head -1)

if [ -n "$STORY_BRANCH" ]; then
  MERGED=""
  git branch -a --merged "$MAIN_REF" 2>/dev/null | sed -E 's#^[* ]+##; s#^remotes/origin/##' | grep -qx "$STORY_BRANCH" && [ "$(git rev-list --count "$MAIN_REF..$STORY_BRANCH" 2>/dev/null)" = 0 ] && MERGED=1
  if [ -n "$MERGED" ]; then
    warn "Nhánh $STORY_BRANCH đã merge vào main — story có thể đã xong"
  else
    ok "Đã có nhánh $STORY_BRANCH ($(git rev-list --count "$MAIN_REF..$STORY_BRANCH" 2>/dev/null || echo '?') commit so với main)"
  fi
  if command -v gh >/dev/null 2>&1; then
    PR=$(gh pr list --head "$STORY_BRANCH" --state open --json number,url -q '.[0].url' 2>/dev/null)
    [ -n "$PR" ] && echo "  PR đang mở: $PR"
  fi
fi

# 3b. hook commit-msg (chặn co-author) có bật không
HP=$(git config core.hooksPath || true)
if [ "$HP" = ".githooks" ]; then ok "Hook commit-msg đang bật (.githooks)"
else warn "core.hooksPath='$HP' — hook chặn co-author KHÔNG chạy; bật: git config core.hooksPath .githooks"; fi

# 4. gh đúng tài khoản (từng gặp: gh pr create báo "must be a collaborator")
if command -v gh >/dev/null 2>&1; then
  LOGIN=$(gh api user -q .login 2>/dev/null)
  if [ "$LOGIN" = "$REPO_OWNER" ]; then ok "gh đăng nhập: $LOGIN"
  else warn "gh đang dùng '$LOGIN', cần '$REPO_OWNER' để mở PR — chạy: gh auth switch -u $REPO_OWNER"; fi
else
  warn "Chưa cài gh — B6 sẽ không mở PR được"
fi

# Kết luận
echo "--"
if [ "$BLOCK" -ne 0 ]; then
  echo "TRẠNG THÁI: DỪNG"; exit 1
elif [ -n "$STORY_BRANCH" ] && [ -z "${MERGED:-}" ]; then
  echo "TRẠNG THÁI: TIẾP TỤC trên $STORY_BRANCH ($DONE/$TOTAL việc xong)"; exit 0
else
  echo "TRẠNG THÁI: BẮT ĐẦU $US ($TOTAL việc)"; exit 0
fi
