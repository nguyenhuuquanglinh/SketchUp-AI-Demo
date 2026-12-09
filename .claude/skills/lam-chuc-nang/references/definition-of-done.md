# Definition of Done và mẫu báo cáo

## Checklist "xong" của một story

Chỉ báo xong (và mở PR) khi tick đủ:

- [ ] Mọi việc `[<US-id>]` trong tasks.md đã `[x]`, hoặc việc chưa làm được ghi rõ lý do trong PR
- [ ] `make test` xanh trên nhánh, chạy ngay trước khi push (không dùng kết quả cũ)
- [ ] Mỗi AS của story có bằng chứng đạt; AS chưa đạt được nêu trong PR
- [ ] Story chạm phần dựng: có tóm tắt đối chiếu nhật ký lệnh cầu nối giả lập ↔ bảng xem trước
- [ ] Story chạm UI: có ảnh chụp màn hình các AS chính
- [ ] Review độc lập (B5) đã chạy; lỗi thật đã sửa, góp ý không sửa có lý do
- [ ] README / docs-AI cập nhật nếu đổi cách dùng, lệnh, API hay bảng DB
- [ ] `check-commits.sh --pr-body` ra exit 0

## Mẫu báo cáo — Điểm dừng 1 (sau B1)

```
**<US-id> – <tên story>** · plan: docs/superpowers/plans/<file>.md
Việc: N (S: a · M: b · L: c) → ước ~X giờ
Rủi ro:
1. <rủi ro> → <cách giảm, việc nào làm sớm>
2. ...
Thứ tự: <lát cắt dọc đầu tiên> → <mở rộng>
Cần bạn quyết: <câu hỏi, hoặc "không có">
Duyệt plan để mình tạo nhánh và bắt đầu code?
```

Giữ ≤ 15 dòng. Chi tiết nằm trong file plan.

## Mẫu báo cáo — Điểm dừng 2 (sau B6)

```
**<US-id> – <tên story>** · PR: <link>
| AS | Đạt? | Bằng chứng |
|---|---|---|
Ước lượng ~X giờ · thực tế ~Y giờ · chênh vì <lý do ngắn, nếu đáng kể>
Chưa xong / nợ kỹ thuật: <danh sách hoặc "không">
Việc sau (ngoài phạm vi, phát hiện khi làm): <danh sách hoặc "không">
Mình không merge — bạn xem PR và merge khi ổn.
```

## Mẫu mô tả PR (theo .github/pull_request_template.md)

```markdown
### Thay đổi gì, vì sao
<US-id>: <1–3 dòng>. Spec: docs-AI/specs/giai-doan-2/spec.md (<US-id>, FR-xx…). Plan: docs/superpowers/plans/<file>.md

### Kiểm tra
- [x] `make test` xanh (<số test> test)
- [ ] Đã thử trên SketchUp thật — chưa có SketchUp Pro; đã đối chiếu bằng cầu nối giả lập (`make bridge-fake`)
- [x] Đã cập nhật README / docs-AI (<file>) — hoặc bỏ tick nếu không cần

| AS | Đạt? | Bằng chứng |
|---|---|---|

### Ghi chú
**Quyết định kỹ thuật:** <chọn gì · bỏ gì · vì sao — 3–5 dòng, chỉ khi không hiển nhiên>
**Nợ kỹ thuật:** <đường tắt cố ý + cách trả>
**Việc sau:** <ngoài phạm vi, phát hiện khi làm>
```

Không thêm dòng "Generated with Claude Code" hay co-author.
