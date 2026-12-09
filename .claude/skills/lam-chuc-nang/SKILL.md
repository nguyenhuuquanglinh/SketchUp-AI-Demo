---
name: lam-chuc-nang
description: >
  Thực hiện trọn một user story của AI Furniture theo quy trình cố định: plan chi tiết → nhánh riêng → TDD →
  make test + kiểm chứng lệnh SketchUp → review → commit + PR. Dùng khi người dùng gõ /lam-chuc-nang <US-id>
  hoặc yêu cầu "làm chức năng US-x". Cần docs-AI/specs/giai-doan-2/tasks.md đã có.
argument-hint: <US-id>
---

# /lam-chuc-nang <US-id>

Đầu vào: `$ARGUMENTS` = mã story (vd `US-1`). Thiếu mã story thì hỏi lại, không tự chọn.
Nguồn sự thật: `docs-AI/specs/giai-doan-2/{spec,plan,tasks}.md`. Bối cảnh thiết kế: `docs-AI/06-prompt-agent-thuc-hien-chuc-nang.md`.

Mỗi story **dừng đúng 2 lần** để người dùng duyệt: sau B1 (plan) và sau B6 (PR). Giữa hai điểm này tự chạy,
trừ khi gặp điều kiện dừng (spec không rõ, test không xanh được, cần làm ngoài phạm vi).

## B0 – Kiểm tra trước khi bắt đầu (sai điều nào thì dừng và báo)
1. `tasks.md` tồn tại và có việc gắn `[<US-id>]`; spec không còn `[NEEDS CLARIFICATION]` cho story này.
   Chưa có `tasks.md` → báo cần chạy phần A (`tdx-dev:dev-plan` → `tdx-pm:pm-tasks` → `tdx-pm:pm-analyze`) trước.
2. Các story phụ thuộc (theo tasks.md) đã merge vào `main`.
3. Working tree sạch; `git checkout main && git pull`.
4. Báo lại một dòng: story gì, bao nhiêu việc, phụ thuộc đã đủ.

## B1 – Plan chi tiết → DỪNG duyệt
- Gọi `superpowers:writing-plans` cho các việc `[<US-id>]` trong tasks.md, bám plan.md và kiến trúc trong README
  ("Thêm loại nội thất", "Thêm lệnh cầu nối", "Thêm bảng DB").
- Lưu `docs/superpowers/plans/YYYY-MM-DD-<us-id>-<slug>.md`.
- **Dừng**, tóm tắt plan (≤ 15 dòng) và hỏi duyệt. Chưa duyệt thì không sang B2.

## B2 – Nhánh
- `git checkout -b feature/<us-id>-<slug>` từ main mới nhất. Commit file plan làm commit đầu.

## B3 – Thực thi bằng TDD
- ≥ 5 việc: `superpowers:subagent-driven-development`; ít hơn: `superpowers:executing-plans`.
- Mỗi việc theo `superpowers:test-driven-development`: test đỏ → code → xanh.
- Code tính toán để trong `extension/ai_cabinet/core/` (Ruby thuần). Dùng SketchUp API mới thì bổ sung
  `extension/test/support/fake_sketchup.rb`. Tra API ở `docs-AI/sketchup-ruby-api/`.
- Thư viện bên ngoài: tra bằng context7 trước khi dùng.
- Sau mỗi việc: `make test` xanh → commit nhỏ, đánh `[x]` việc đó trong tasks.md trong cùng commit.
- Gặp chỗ spec/plan không nói: dừng hỏi, không đoán.

## B4 – Kiểm chứng
- `make test` xanh toàn bộ (`superpowers:verification-before-completion`: chạy lệnh, đọc output, rồi mới kết luận).
- Story chạm phần dựng: chạy đối chiếu nhật ký lệnh cầu nối giả lập ↔ bảng xem trước (US-0), đính kèm tóm tắt.
- Story chạm UI: `make up`, kiểm bằng playwright các AS của story; chụp ảnh màn hình để đưa vào PR.
- Đối chiếu từng AS của story: đạt / chưa đạt, kèm bằng chứng.

## B5 – Review
- Gọi subagent `feature-dev:code-reviewer` trên diff `main...HEAD`, đưa spec của story làm tiêu chí; không đưa kết luận của mình.
- Story chạm `extension/ai_cabinet/bridge/`, token hoặc cổng mạng: thêm `tdx-techlead:techlead-deep-code-review`.
- Sửa các lỗi thật (`superpowers:receiving-code-review`), chạy lại B4.

## B6 – Commit + PR → DỪNG
- Kiểm tra mọi commit (`git log main..HEAD --format='%an %ae%n%b'`): tác giả `nguyenhuuquanglinh`,
  không `Co-Authored-By`, không "Generated with Claude Code". Quy tắc này ưu tiên hơn attribution mặc định của công cụ.
- `git push -u origin <nhánh>`; `gh pr create --base main` theo `.github/pull_request_template.md`:
  thay đổi gì/vì sao (dẫn US + FR), kiểm tra (make test, bằng chứng nhật ký lệnh / ảnh UI), ghi chú (việc còn dở, rủi ro).
  Mô tả PR không có dòng "Generated with Claude Code".
- **Dừng**: báo link PR, bảng AS đạt/chưa, việc ngoài phạm vi phát hiện được. Không merge.

## Cấm
Làm trên main · merge PR · push --force · thêm eval vào cầu nối · mở cổng ngoài 127.0.0.1 · bỏ/tắt test cho xanh ·
sửa ngoài phạm vi story (ghi vào "Ghi chú" của PR) · nói "đã chạy trên SketchUp" khi chỉ chạy giả lập.
