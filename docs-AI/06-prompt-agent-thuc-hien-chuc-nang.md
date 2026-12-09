# 06 – Prompt: agent thực hiện từng chức năng

- Ngày: 2026-12-08
- Trạng thái: **Đã duyệt (Q1–Q5 theo đề xuất).** Agent đã tạo: [`.claude/skills/lam-chuc-nang/SKILL.md`](../.claude/skills/lam-chuc-nang/SKILL.md).
- Liên quan: [05 – prompt kế hoạch](05-prompt-ke-hoach-chuc-nang.md) (phần B), [spec giai đoạn 2](specs/giai-doan-2/spec.md)

---

## 1. Phân tích yêu cầu

**Bạn muốn:** một "agent" để mỗi lần làm một chức năng (user story), AI tự đi đúng chuỗi bước đã thống nhất ở phần B của 05, không phải nhắc lại từng bước.

**Chuỗi bước cần ép AI tuân theo (mỗi story):**

```
B1 lập plan chi tiết ─► B2 nhánh riêng ─► B3 TDD từng việc ─► B4 make test + kiểm chứng lệnh
   ─► B5 review ─► B6 commit + PR  ─► DỪNG chờ bạn merge
```

**Điều kiện đầu vào:** agent chỉ chạy được khi đã có `docs-AI/specs/giai-doan-2/tasks.md` (từ phần A: A3 `dev-plan` → A4 `pm-tasks` → A5 `pm-analyze`). **Hiện chưa có**, nên trình tự là: chạy xong phần A → tạo agent → chạy agent cho US đầu tiên.

### Chọn cách hiện thực "agent"

Claude Code có 3 cách. Cách 2 hợp nhất:

| Cách | Là gì | Vì sao không / có |
|---|---|---|
| 1. Subagent (`.claude/agents/*.md`) | Một AI con chạy nền, trả về bản tóm tắt | **Không hợp làm người điều phối:** không hỏi bạn giữa chừng được (không có điểm dừng duyệt), không tự gọi subagent khác, bạn không thấy nó làm gì cho tới khi xong. Chỉ hợp cho việc hẹp như review |
| **2. Skill dự án (`.claude/skills/lam-chuc-nang/SKILL.md`)** | Bộ hướng dẫn nạp vào phiên chính khi gõ `/lam-chuc-nang US-1` | **Chọn.** Chạy trong phiên bạn đang thấy; gọi được các skill khác (superpowers, tdx-dev), gọi subagent, dừng hỏi bạn ở điểm duyệt. Commit vào repo nên dùng lại mỗi story |
| 3. Workflow script | Kịch bản điều phối nhiều agent tự động | Tốn token, khó dừng hỏi giữa chừng; thừa cho dự án một người |

Kết hợp thêm **một subagent review chỉ đọc** (dùng agent sẵn có `feature-dev:code-reviewer`) ở B5, để có góc nhìn không bị "đóng khung" bởi phiên đang code.

### Rào chắn bắt buộc (lấy từ quy tắc dự án)

- Commit chỉ tác giả `nguyenhuuquanglinh`, **không** `Co-Authored-By`, **không** "Generated with Claude Code" (CLAUDE.md).
- Không làm trên `main`; mỗi story một nhánh `feature/<us>-<slug>` tách từ `main` mới nhất.
- **Không merge PR**; không push `--force`; không sửa ngoài phạm vi story (phát hiện thì ghi vào "Ghi chú" của PR).
- Không thêm `eval` vào cầu nối; cổng chỉ `127.0.0.1` (docs-AI/03).
- `make test` phải xanh trước mỗi commit; không tắt / bỏ qua test để cho xanh.
- Chưa có SketchUp Pro: kiểm chứng bằng nhật ký lệnh của cầu nối giả lập (US-0), không tuyên bố "đã chạy trên SketchUp".
- Theo đúng spec + plan; chỗ spec chưa nói thì **dừng hỏi**, không tự đoán (ghi `[NEEDS CLARIFICATION]`).

---

## 2. Điểm cần bạn quyết

| # | Câu hỏi | Đề xuất |
|---|---|---|
| Q1 | Mức tự chủ: dừng ở đâu? | **Dừng 2 lần mỗi story:** sau B1 (duyệt plan chi tiết) và sau B6 (PR đã mở). Giữa hai điểm, tự chạy |
| Q2 | Có tự push và mở PR không? | **Có** (bạn đã đồng ý quy trình PR). Không merge |
| Q3 | Thực thi B3 bằng gì? | **`superpowers:subagent-driven-development`** (mỗi việc một subagent + review giữa các việc) khi story ≥ 5 việc; ít hơn thì `executing-plans` trong phiên |
| Q4 | Tên lệnh | `/lam-chuc-nang <US-id>`, vd `/lam-chuc-nang US-0` |
| Q5 | Cập nhật tiến độ ở đâu? | Đánh dấu `[x]` trong `tasks.md` cùng commit của việc đó; không dùng Plane |

---

## 3. Bản nháp skill sẽ tạo

File: `.claude/skills/lam-chuc-nang/SKILL.md` (commit vào repo).

````markdown
---
name: lam-chuc-nang
description: >
  Thực hiện trọn một user story của AI Furniture theo quy trình cố định: plan chi tiết → nhánh riêng → TDD →
  make test + kiểm chứng lệnh SketchUp → review → commit + PR. Dùng khi người dùng gõ /lam-chuc-nang <US-id>
  hoặc yêu cầu "làm chức năng US-x". Cần docs-AI/specs/giai-doan-2/tasks.md đã có.
---

# /lam-chuc-nang <US-id>

Đầu vào: `$ARGUMENTS` = mã story (vd `US-1`). Nguồn sự thật: `docs-AI/specs/giai-doan-2/{spec,plan,tasks}.md`.

## B0 – Kiểm tra trước khi bắt đầu (dừng nếu sai)
1. `tasks.md` tồn tại và có việc gắn `[<US-id>]`; spec không còn `[NEEDS CLARIFICATION]` cho story này.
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
- Sau mỗi việc: `make test` xanh → commit nhỏ, đánh `[x]` việc đó trong tasks.md.
- Gặp chỗ spec/plan không nói: dừng hỏi, không đoán.

## B4 – Kiểm chứng
- `make test` xanh toàn bộ (`superpowers:verification-before-completion`: chạy lệnh, đọc output, rồi mới kết luận).
- Story chạm phần dựng: chạy đối chiếu nhật ký lệnh cầu nối giả lập ↔ bảng xem trước (US-0), đính kèm tóm tắt.
- Story chạm UI: `make up`, kiểm bằng playwright các AS của story; chụp ảnh màn hình để đưa vào PR.
- Đối chiếu từng AS-x.y của story: đạt / chưa đạt, kèm bằng chứng.

## B5 – Review
- Gọi subagent `feature-dev:code-reviewer` trên diff `main...HEAD`, đưa spec của story làm tiêu chí; không đưa kết luận của mình.
- Story chạm `extension/ai_cabinet/bridge/`, token hoặc cổng mạng: thêm `tdx-techlead:techlead-deep-code-review`.
- Sửa các lỗi thật (`superpowers:receiving-code-review`), chạy lại B4.

## B6 – Commit + PR → DỪNG
- Kiểm tra mọi commit: tác giả `nguyenhuuquanglinh`, không `Co-Authored-By`, không "Generated with Claude Code".
- `git push -u origin <nhánh>`; `gh pr create --base main` theo `.github/pull_request_template.md`:
  thay đổi gì/vì sao (dẫn US + FR), kiểm tra (make test, bằng chứng nhật ký lệnh / ảnh UI), ghi chú (việc còn dở, rủi ro).
- **Dừng**: báo link PR, bảng AS đạt/chưa, việc ngoài phạm vi phát hiện được. Không merge.

## Cấm
Làm trên main · merge PR · push --force · thêm eval vào cầu nối · mở cổng ngoài 127.0.0.1 · bỏ/tắt test cho xanh ·
sửa ngoài phạm vi story · nói "đã chạy trên SketchUp" khi chỉ chạy giả lập.
````

---

## 4. Sau khi bạn duyệt file này

1. Chạy phần A còn lại: `dev-plan` → `pm-tasks` → `pm-analyze` → bạn duyệt `plan.md` + `tasks.md`.
2. Tạo `.claude/skills/lam-chuc-nang/SKILL.md` theo mục 3 (đã sửa theo câu trả lời Q1–Q5), commit + PR.
3. Thử `/lam-chuc-nang US-0` (story đầu tiên theo tasks.md).
