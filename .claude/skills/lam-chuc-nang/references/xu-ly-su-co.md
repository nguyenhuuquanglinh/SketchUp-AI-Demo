# Xử lý sự cố

Nguyên tắc chung: tìm nguyên nhân trước khi sửa; không vá để "cho qua". Sự cố ngoài phạm vi story thì ghi vào PR, không tự sửa lan.

## `make test` đỏ ở chỗ story không đụng tới
1. `git stash` (nếu có thay đổi) → `git checkout main` → `make test`.
2. Main cũng đỏ → lỗi có sẵn: dừng, báo người dùng kèm tên test và output. Không sửa trên nhánh story.
3. Main xanh → nhánh mình gây ra (ảnh hưởng gián tiếp). Coi là lỗi của story, sửa theo TDD.

## Một lỗi sửa mãi không xong
Đếm số cách đã thử. Đến lần thứ 3 → dừng vá, gọi `superpowers:systematic-debugging`. Vẫn kẹt → báo người dùng: triệu chứng, đã thử gì, giả thuyết còn lại.

## Conflict khi cập nhật từ main
- Nhánh **chưa push**: `git rebase origin/main`, giải conflict, `make test`.
- Nhánh **đã push / có PR**: `git merge origin/main` (không rebase để khỏi phải force push), giải conflict, `make test`.
- Conflict ở `tasks.md`: giữ cả hai phía; dấu `[x]` nào đúng với code thì giữ.

## Docker / `make up` không lên
`docker compose ps` và `make logs`. Docker Desktop chưa chạy → báo người dùng mở. Cổng bận → báo cổng nào, không đổi cấu hình cổng của dự án.
Test Ruby của core/ không cần Docker — vẫn làm tiếp được phần đó.

## `gh pr create` báo "must be a collaborator" / sai tài khoản
`gh` đang đăng nhập tài khoản khác chủ repo. Báo người dùng chạy `gh auth switch -u nguyenhuuquanglinh`
(đã gặp ở PR #3). Không tự đổi tài khoản.

## Commit sai tác giả / có co-author
Chỉ sửa khi nhánh **chưa push**:
```bash
git config user.name   # phải là nguyenhuuquanglinh; sai thì báo người dùng, không tự đổi config toàn máy
FILTER_BRANCH_SQUELCH_WARNING=1 git filter-branch -f \
  --env-filter 'export GIT_AUTHOR_NAME=nguyenhuuquanglinh GIT_COMMITTER_NAME=nguyenhuuquanglinh GIT_AUTHOR_EMAIL="$(git config user.email)" GIT_COMMITTER_EMAIL="$(git config user.email)"' \
  --msg-filter "sed -e '/^[Cc]o-[Aa]uthored-[Bb]y:/d' -e '/Generated with/d'" \
  origin/main..HEAD
bash .claude/skills/lam-chuc-nang/scripts/check-commits.sh
```
Hook `.githooks/commit-msg` thường đã chặn từ trước; nếu nó không chạy, kiểm `git config core.hooksPath` (phải là `.githooks`).
Nhánh **đã push** → dừng, báo người dùng (sửa sẽ phải force push).

## Phiên chat bị ngắt giữa chừng
Chạy lại `/lam-chuc-nang <US-id>`. Preflight thấy nhánh `feature/us-<n>-*` → trạng thái TIẾP TỤC.
Việc dở chưa commit: `git status` / `git diff` để xem, chạy `make test`, quyết định giữ hay bỏ trước khi đi tiếp.
