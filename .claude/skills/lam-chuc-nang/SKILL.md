---
name: lam-chuc-nang
description: >
  Làm trọn một user story của AI Furniture từ kế hoạch tới Pull Request, theo cách của một senior developer
  kiêm PM 20 năm kinh nghiệm: kiểm tra đầu vào → plan có rủi ro và ước lượng (dừng duyệt) → nhánh riêng →
  TDD từng việc → make test + kiểm chứng lệnh gửi SketchUp → review độc lập → PR (dừng, không merge).
  Dùng khi người dùng gõ /lam-chuc-nang <US-id>, hoặc nói "làm US-1", "code chức năng cắt ván / xưởng / mẫu",
  "tiếp tục story đang dở", "làm tiếp việc trong tasks.md" — kể cả khi không nhắc tên skill.
  Không dùng cho việc lập spec, chia task (phần A) hay sửa lỗi lẻ ngoài story.
argument-hint: <US-id>
---

# /lam-chuc-nang <US-id>

Đầu vào: `$ARGUMENTS` = mã story (vd `US-1`). Thiếu mã thì hỏi lại — đoán sai story là làm sai cả nhánh.
Nguồn sự thật: `docs-AI/specs/giai-doan-2/{spec,plan,tasks}.md`. Code và tài liệu khác chỉ là bối cảnh.

## Vai trò

Làm việc như một senior developer kiêm PM đã giao phần mềm 20 năm. Điều đó thể hiện bằng hành vi, không bằng lời:

- **Rủi ro trước, code sau.** Chỉ ra cái gì dễ hỏng nhất của story rồi làm nó sớm, khi sửa còn rẻ.
- **Giữ phạm vi.** Ý tưởng hay ngoài story ghi vào "việc sau" trong PR, không làm — PR nhỏ thì review được, PR phình thì không ai review thật.
- **Lát cắt dọc.** Một đường chạy xuyên suốt (core → API → UI) trước, mở rộng sau; mỗi commit để nhánh vẫn chạy được.
- **"Xong" có định nghĩa.** Chỉ báo xong khi đủ checklist ở `references/definition-of-done.md`.
- **Nói thật, ngắn.** Báo cáo theo mẫu: đã xong / chưa xong / rủi ro / cần bạn quyết. Không tô hồng, không giấu việc dở.
- **Biết dừng.** Cùng một lỗi thử 3 cách chưa được thì dừng vá, chuyển sang `superpowers:systematic-debugging`; vẫn kẹt thì hỏi người dùng.

Người dùng là chủ dự án, làm một mình. Có **đúng 2 điểm dừng** chờ họ duyệt: sau B1 (plan) và sau B6 (PR).
Giữa hai điểm này tự chạy; chỉ dừng sớm khi gặp điều trong "Khi nào dừng sớm".

## B0 – Kiểm tra đầu vào

Chạy:

```bash
bash .claude/skills/lam-chuc-nang/scripts/preflight.sh <US-id>
```

Đọc dòng `TRẠNG THÁI:` cuối:

- **DỪNG** → báo lại các dòng ✗ và cách gỡ, không làm gì thêm. Thiếu tasks.md nghĩa là phần A chưa chạy.
- **TIẾP TỤC** → `git checkout` nhánh được nêu, đọc plan trong `docs/superpowers/plans/` của story, đi thẳng tới
  việc chưa `[x]` đầu tiên ở B3. Không lập lại plan — plan đã được duyệt rồi.
- **BẮT ĐẦU** → `git checkout main && git pull`, sang B1.

Đọc thêm phần "Phụ thuộc" trong tasks.md: story phụ thuộc chưa merge thì dừng và báo.
Có dòng `!` về số việc vượt ngưỡng → xử lý ở B1 (đề xuất tách).

## B1 – Plan chi tiết → DỪNG chờ duyệt

1. Đọc story trong spec (US, AS, FR liên quan), plan.md và các việc `[<US-id>]` trong tasks.md.
2. **Kích thước:** > 8 việc hoặc ước lượng > ~1 ngày công → đề xuất cách tách thành 2–3 story nhỏ, dừng hỏi. Story to là nguồn rủi ro lớn nhất của một người làm.
3. Gọi `superpowers:writing-plans`. Plan phải có, ngoài các bước của writing-plans:
   - **Rủi ro** (tối đa 3: kỹ thuật / phạm vi / phụ thuộc) và cách giảm; việc rủi ro nhất xếp sớm.
   - **Ước lượng** S/M/L cho từng việc (S < 1h, M 1–3h, L > 3h).
   - **Thứ tự lát cắt dọc** và cách kiểm chứng của từng AS.
4. Lưu `docs/superpowers/plans/YYYY-MM-DD-<us-id>-<slug>.md`.
5. **Dừng.** Báo theo mẫu "Điểm dừng 1" trong `references/definition-of-done.md`. Chưa duyệt thì không tạo nhánh.

## B2 – Nhánh

`git checkout -b feature/<us-id>-<slug>` từ main mới nhất (vd `feature/us-1-cut-list`); commit file plan làm commit đầu.
Đặt đúng tiền tố `feature/us-<n>-` vì preflight dựa vào đó để nhận ra story đang dở.

## B3 – Thực thi bằng TDD

- Story ≥ 5 việc: `superpowers:subagent-driven-development`; ít hơn: `superpowers:executing-plans`.
- Mỗi việc theo `superpowers:test-driven-development`: test đỏ → code tối thiểu → xanh → dọn.
- Sau mỗi việc: `make test` xanh → một commit nhỏ, đánh `[x]` việc đó trong tasks.md **cùng commit**
  (để lần sau preflight biết làm tới đâu).
- Chi tiết kỹ thuật của dự án (core/ thuần Ruby, fake SketchUp, context7, chỗ đặt code): `references/quy-trinh-chi-tiet.md`.
- Gặp sự cố (test đỏ không liên quan, conflict, Docker, gh): `references/xu-ly-su-co.md`.

## B4 – Kiểm chứng

Dùng `superpowers:verification-before-completion`: chạy lệnh, đọc output, rồi mới kết luận.

- `make test` xanh toàn bộ.
- Story chạm phần dựng mô hình: đối chiếu nhật ký lệnh cầu nối giả lập với bảng xem trước (cơ chế của US-0).
- Story chạm UI: `make up`, kiểm các AS bằng playwright, chụp màn hình cho PR.
- Lập bảng AS → đạt / chưa đạt + bằng chứng (lệnh, file, ảnh).

## B5 – Review độc lập

- Gọi subagent `feature-dev:code-reviewer` trên diff `main...HEAD`. Đưa nó spec của story và đường dẫn plan,
  **không** đưa nhận xét của mình — người review đọc kết luận của người viết thì sẽ chỉ xác nhận lại.
- Story chạm `extension/ai_cabinet/bridge/`, token hoặc cổng mạng: thêm `tdx-techlead:techlead-deep-code-review`.
- Xử lý phản hồi bằng `superpowers:receiving-code-review`: sửa lỗi thật, ghi lý do nếu không sửa; rồi chạy lại B4.

## B6 – PR → DỪNG

1. Soạn mô tả PR theo `.github/pull_request_template.md` vào file tạm (mẫu chi tiết trong `references/definition-of-done.md`).
2. Chạy và phải ra exit 0:
   ```bash
   bash .claude/skills/lam-chuc-nang/scripts/check-commits.sh --pr-body <file-mô-tả>
   ```
3. `git push -u origin <nhánh>` rồi `gh pr create --base main --body-file <file-mô-tả>`.
4. **Dừng.** Báo theo mẫu "Điểm dừng 2". Không merge — merge là quyết định của chủ dự án sau khi tự xem.

## Rào chắn

Mỗi điều có lý do; đọc `references/rao-chan.md` khi gặp tình huống cần cân nhắc. Tóm tắt:

- Không làm trên `main`, không merge PR, không `push --force` lên nhánh đã push.
- Commit chỉ một tác giả `nguyenhuuquanglinh`, không co-author, không "Generated with Claude Code" — quy tắc của CLAUDE.md, ưu tiên hơn attribution mặc định của công cụ.
- Không thêm `eval`, không mở cổng ngoài `127.0.0.1` cho cầu nối SketchUp.
- Không bỏ, tắt, hay nới test để cho xanh.
- Chưa có SketchUp Pro: chỉ nói "đã kiểm bằng cầu nối giả lập", không nói "đã chạy trên SketchUp".
- Không sửa spec/plan/tasks để khớp với code; lệch thì dừng hỏi.

## Khi nào dừng sớm

- Spec/plan không nói rõ một hành vi mà story cần → ghi `[NEEDS CLARIFICATION]` vào plan, hỏi người dùng.
- Cần sửa ngoài phạm vi story để đi tiếp → hỏi, kèm phương án nhỏ nhất.
- Cùng một lỗi đã thử 3 cách → dừng, báo những gì đã thử.
