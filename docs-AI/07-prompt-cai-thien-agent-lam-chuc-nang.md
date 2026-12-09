# 07 – Prompt: viết lại agent `/lam-chuc-nang` theo chuẩn anthropics/skills

- Ngày: 2026-12-09
- Trạng thái: **Đã chạy (Q1–Q4 theo đề xuất).** Skill v2 ở [`.claude/skills/lam-chuc-nang/`](../.claude/skills/lam-chuc-nang/SKILL.md); test dạng thư mục trong `evals/` (chuẩn mới của skill-creator thay cho `evals.json`).
- Liên quan: [06 – agent thực hiện chức năng](06-prompt-agent-thuc-hien-chuc-nang.md), skill hiện tại [`.claude/skills/lam-chuc-nang/SKILL.md`](../.claude/skills/lam-chuc-nang/SKILL.md)

---

## 1. Chuẩn anthropics/skills (tóm tắt những gì áp dụng)

Nguồn: repo `anthropics/skills` (đặc tả ở agentskills.io/specification, skill mẫu `skills/skill-creator/SKILL.md`). Máy đã có sẵn skill `anthropic-skills:skill-creator`, dùng nó làm công cụ viết lại.

| Chuẩn | Nội dung | Skill hiện tại |
|---|---|---|
| Cấu trúc thư mục | `SKILL.md` + tuỳ chọn `scripts/` (code chạy lặp lại), `references/` (tài liệu nạp khi cần), `assets/` (mẫu dùng trong output) | Chỉ có `SKILL.md` |
| Frontmatter | `name` (chữ thường, số, gạch nối; trùng tên thư mục) + `description` (làm gì **và khi nào dùng**, ≤ 1024 ký tự; viết hơi "chủ động" vì Claude hay bỏ sót skill) | Đạt, description có thể chủ động hơn |
| Nạp dần (progressive disclosure) | Metadata luôn nạp → thân SKILL.md khi kích hoạt (< 500 dòng) → references/scripts khi cần, có chỉ dẫn rõ "đọc file nào khi nào" | Mọi thứ dồn trong một file |
| Giải thích "vì sao" | Hạn chế MUST/NEVER viết hoa; giải thích lý do để model tự suy được tình huống chưa ghi | Mục "Cấm" chỉ liệt kê, không có lý do |
| Câu mệnh lệnh | Viết dạng "Làm X", không "Bạn nên…" | Đạt |
| Đóng gói việc lặp lại | Việc lần nào cũng làm giống nhau → script trong `scripts/` | Kiểm tra đầu vào (B0) và kiểm tra tác giả commit (B6) đang để AI tự gõ lệnh |
| Test skill | `evals/evals.json` chứa các prompt thử; chạy có-skill vs không-skill, chấm theo assertion, lặp lại | Chưa có |

## 2. Vai trò: senior developer + PM 20 năm kinh nghiệm

Không chỉ là "giọng văn". Vai trò này đổi **cách agent ra quyết định** ở các điểm sau:

| Thói quen của người 20 năm | Thành hành vi cụ thể trong skill |
|---|---|
| Rủi ro trước, code sau | B1 liệt kê 3 rủi ro lớn nhất của story (kỹ thuật / phạm vi / phụ thuộc) và cách giảm, trước khi chia việc |
| Chặn phình phạm vi | Story > ~1 ngày công hoặc > 8 việc → đề xuất tách nhỏ trước khi làm. Ý tưởng hay ngoài phạm vi → ghi "việc sau", không làm |
| Lát cắt dọc nhỏ | Thứ tự việc: một đường chạy xuyên suốt (core → API → UI) trước, mở rộng sau; mỗi commit để `main` vẫn chạy được |
| Định nghĩa hoàn thành rõ | Checklist DoD dùng chung (test, AS, docs, PR) — chưa tick đủ thì chưa báo "xong" |
| Quyết định có ghi lại | Lựa chọn kỹ thuật không hiển nhiên → 3–5 dòng ADR trong mục "Ghi chú" của PR (chọn gì, bỏ gì, vì sao) |
| Báo cáo trung thực, ngắn | Điểm dừng báo theo mẫu cố định: đã xong / chưa xong / rủi ro / cần bạn quyết. Ước lượng ở B1, đối chiếu thực tế ở B6 |
| Biết khi nào dừng | Cùng một lỗi sửa 3 lần không được → dừng, gọi `superpowers:systematic-debugging`, báo người dùng; không vá chồng |
| Nợ kỹ thuật minh bạch | Đường tắt cố ý → ghi vào PR mục "Nợ kỹ thuật" kèm cách trả |

## 3. Lỗ hổng của bản hiện tại cần lấp

1. **Làm dở giữa chừng không tiếp tục được**: phiên chat hết context hoặc tắt máy → chạy lại `/lam-chuc-nang US-1` sẽ làm lại từ B0. Cần: phát hiện nhánh `feature/<us>-*` đã có + đọc `[x]` trong tasks.md để **tiếp tục từ việc chưa xong**.
2. **Không có kịch bản sự cố**: `make test` đỏ ở chỗ không liên quan, conflict khi pull main, Docker không lên, `gh` sai tài khoản (đã gặp ở PR #3).
3. **Không kiểm tra kích thước story** trước khi làm.
4. **B0 và B6 để AI tự gõ lệnh kiểm tra** → dễ sót, mỗi lần một kiểu.
5. **Không có test cho chính skill** → sửa skill xong không biết tốt hơn hay tệ đi.

## 4. Cấu trúc đích

```
.claude/skills/lam-chuc-nang/
├── SKILL.md                    # ≤ 200 dòng: vai trò, luồng B0–B6, điểm dừng, chỉ dẫn sang references/scripts
├── references/
│   ├── quy-trinh-chi-tiet.md   # chi tiết từng bước B0–B6, skill nào gọi ở đâu
│   ├── definition-of-done.md   # checklist DoD + mẫu báo cáo ở 2 điểm dừng
│   ├── xu-ly-su-co.md          # playbook: test đỏ, conflict, docker, gh sai tài khoản, làm dở giữa chừng
│   └── rao-chan.md             # các điều không làm + LÝ DO của từng điều (CLAUDE.md, bảo mật cầu nối, chưa có SketchUp Pro)
├── scripts/
│   ├── preflight.sh            # B0: tasks.md, việc [US-x], phụ thuộc đã merge, tree sạch, gh đúng tài khoản; in trạng thái tiếp tục
│   └── check-commits.sh        # B6: tác giả, co-author, dòng "Generated" trên main..HEAD; exit ≠ 0 nếu vi phạm
└── evals/
    └── evals.json              # 4–5 prompt thử (mục 5.3)
```

## 5. Prompt để chạy

### 5.1 Lệnh

```
Dùng skill anthropic-skills:skill-creator, chế độ "cải thiện skill có sẵn".
Đầu vào: docs-AI/07-prompt-cai-thien-agent-lam-chuc-nang.md (file này) + .claude/skills/lam-chuc-nang/SKILL.md.
Làm trên nhánh chore/skill-lam-chuc-nang-v2.
```

### 5.2 Yêu cầu cho bản viết lại

```
Viết lại skill lam-chuc-nang theo chuẩn anthropics/skills (mục 1) và cấu trúc đích (mục 4).

Vai trò: agent hành xử như một senior developer kiêm PM 20 năm kinh nghiệm phát triển phần mềm,
cụ thể hoá bằng các hành vi ở mục 2 — không viết kiểu "bạn là chuyên gia…" chung chung.

Giữ nguyên (đã được duyệt ở 06):
- Luồng B0–B6, 2 điểm dừng (sau plan, sau PR), không merge.
- Các skill được gọi: writing-plans, subagent-driven-development / executing-plans (ngưỡng 5 việc),
  test-driven-development, verification-before-completion, feature-dev:code-reviewer,
  techlead-deep-code-review (khi chạm bridge/token/mạng), receiving-code-review.
- Mọi rào chắn của 06 mục "Rào chắn bắt buộc"; quy tắc commit của CLAUDE.md.

Bổ sung (mục 3): tiếp tục khi làm dở, playbook sự cố, kiểm tra kích thước story, 2 script, evals.

Cách viết:
- SKILL.md ≤ 200 dòng, tiếng Việt, câu mệnh lệnh; mỗi rào chắn kèm một câu "vì sao".
- description viết chủ động, gồm cả cách gọi tự nhiên: "làm US-1", "code chức năng cắt ván", "tiếp tục story đang dở".
- Script: bash thuần, chạy được trên macOS, không cần cài thêm; có `--help`; in kết quả dễ đọc.
- Không đổi code sản phẩm, không đổi spec/plan/tasks.
```

### 5.3 Evals (prompt thử)

| # | Tình huống | Kỳ vọng |
|---|---|---|
| 1 | `/lam-chuc-nang US-1` khi chưa có tasks.md | Dừng ở B0, chỉ ra cần chạy phần A, không tạo nhánh |
| 2 | `/lam-chuc-nang US-0` khi mọi điều kiện đủ | Ra plan có mục rủi ro + ước lượng, rồi dừng chờ duyệt; chưa tạo nhánh code |
| 3 | "tiếp tục US-2" khi nhánh đã có, 3/7 việc `[x]` | Nhận ra trạng thái, đi tiếp từ việc thứ 4, không làm lại plan |
| 4 | Story có 12 việc | Đề xuất tách story trước khi làm |
| 5 | Commit trên nhánh có dòng `Co-Authored-By` | `check-commits.sh` báo lỗi, agent sửa lịch sử nhánh (chưa push) rồi mới tạo PR |

Chạy evals 1, 4, 5 được ngay (không cần tasks.md thật — dùng thư mục giả trong workspace của skill-creator).
Evals 2, 3 chạy sau khi xong phần A.

### 5.4 Đầu ra mong đợi

- Thư mục skill mới theo mục 4, commit trên nhánh `chore/skill-lam-chuc-nang-v2`.
- Bảng so sánh bản cũ ↔ bản mới (đổi gì, vì sao) và kết quả evals.
- Dừng chờ duyệt trước khi push / mở PR.

## 6. Điểm cần bạn quyết

| # | Câu hỏi | Đề xuất |
|---|---|---|
| Q1 | Ngưỡng tách story | > 8 việc hoặc > ~1 ngày công |
| Q2 | Có chạy evals đầy đủ (có-skill vs không-skill, chấm điểm, viewer) không? | **Chạy gọn**: chỉ evals 1, 4, 5, chấm tay — đủ cho dự án một người, tiết kiệm token |
| Q3 | Mức "giọng" PM: có ước lượng giờ công ở B1 không? | Có, dạng S/M/L cho từng việc, đối chiếu thực tế ở B6 |
| Q4 | Có tối ưu description bằng script của skill-creator không? | Không — chỉ một skill, chỉnh tay là đủ |
