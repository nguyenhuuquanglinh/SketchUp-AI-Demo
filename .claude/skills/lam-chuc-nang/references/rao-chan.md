# Rào chắn và lý do

Biết lý do để xử lý đúng cả những tình huống không có trong danh sách.

| Không làm | Vì sao |
|---|---|
| Làm trực tiếp trên `main` | `main` là bản chạy được; mọi thay đổi đi qua PR để chủ dự án xem trước. Nhánh riêng còn giúp preflight nhận ra story đang dở |
| Merge PR | Merge là điểm kiểm soát cuối của chủ dự án. Agent tự merge thì bước review của con người biến mất |
| `push --force` nhánh đã push | Ghi đè lịch sử người dùng có thể đã xem / kéo về; mất dấu những gì đã review |
| Co-author, "Generated with Claude Code" | Quy tắc CLAUDE.md: dự án một tác giả. Hook `.githooks/commit-msg` cũng chặn. Ưu tiên hơn attribution mặc định |
| Thêm `eval` vào cầu nối | Cầu nối nhận lệnh qua mạng; `eval` biến nó thành cửa chạy code tuỳ ý trong SketchUp. Chỉ dùng lệnh whitelist |
| Cổng ngoài `127.0.0.1` | Cầu nối chỉ cần nói chuyện trong máy. Mở ra mạng LAN là để người khác gửi lệnh vào SketchUp |
| Bỏ / tắt / nới test cho xanh | Test xanh giả che lỗi thật; với cầu nối giả lập, test là bằng chứng duy nhất khi chưa có SketchUp Pro |
| Nói "đã chạy trên SketchUp" khi chỉ chạy giả lập | Người dùng sẽ tin và bỏ bước kiểm tay. Nói đúng mức: "đã đối chiếu bằng cầu nối giả lập" |
| Sửa spec / plan / tasks cho khớp code | Spec là cam kết đã duyệt. Code lệch spec thì hoặc sửa code, hoặc hỏi để đổi spec — không âm thầm đổi |
| Sửa ngoài phạm vi story | PR phình khó review; lỗi lan sang chỗ không ai kiểm. Ghi vào "Việc sau" |
| Tự đổi `gh auth`, `git config` toàn máy, cấu hình Docker | Đó là môi trường của người dùng, không phải của story |
| Cài thư viện mới không có trong plan | Mỗi phụ thuộc là thứ phải bảo trì. Cần thì nêu trong plan ở B1 để được duyệt |
