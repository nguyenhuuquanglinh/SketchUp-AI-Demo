# Giới hạn của giả lập và kiểm tra tay trên SketchUp Pro

`make bridge-fake` thay SketchUp khi thử: nó nhận đúng lệnh `build_furniture`, ghi lại từng lời gọi API và lưu nhật ký vào `tmp/bridge-logs/`. `make verify-log` đối chiếu nhật ký với kích thước kỳ vọng. Giả lập **không phải** SketchUp, nên có việc nó chứng minh được và có việc không.

## Giả lập chứng minh được

- Extension gọi các hàm này của giả lập, theo thứ tự này; mọi lời gọi nằm trong đúng một cặp `start_operation` / `commit_operation`.
- Kích thước và vị trí từng tấm đúng theo mm (sai lệch ≤ 0,5 mm).
- Đúng một bước Undo: một `start_operation`, một `commit_operation`.
- Vật liệu và vai trò của từng tấm.
- Lỗi giữa chừng thì extension gọi `abort_operation`.

## Giả lập không chứng minh được

- SketchUp thật có đúng các tên hàm và chữ ký tham số như giả lập hay không (giả lập do ta viết, không phải API gốc).
- Hủy thao tác có thực sự hoàn tác model hay không: giả lập chỉ chứng minh `abort_operation` được gọi, không chứng minh model được khôi phục.
- Hướng mặt và pháp tuyến thật của face (mặt trước / sau có thể bị lật).
- Đơn vị nội bộ của SketchUp (inch) khi làm tròn: mm → inch → mm có thể lệch.
- Khác biệt giữa các phiên bản SketchUp.
- Hiệu năng khi dựng món lớn (nhiều tấm, nhiều khoang).
- Hiển thị vật liệu trong viewport (màu, texture).

Các mục này chỉ kiểm được trên SketchUp thật, theo danh sách dưới.

## Checklist khi có SketchUp Pro

Chưa chạy trên SketchUp thật thì chưa tick.

- [ ] Cài `.rbz` (`make package`, rồi Extension Manager → Install), hoặc `make link`.
- [ ] Dán token (`make token`) vào **Extensions → AI Furniture → Cài đặt kết nối…**, bật cầu nối, thanh trạng thái web báo "đã kết nối".
- [ ] Dựng đủ 9 loại nội thất từ web, mỗi loại ít nhất một lần.
- [ ] Mỗi món: bấm Undo (Ctrl/Cmd+Z) một lần thì cả món biến mất.
- [ ] Mỗi món: đo kích thước bằng Tape Measure, khớp bảng xem trước trên web.
- [ ] Mỗi tấm: Entity Info đúng tên và đúng vật liệu.
- [ ] Mặt các tấm quay đúng hướng, không bị lật (bật Back Faces Style để soi).
- [ ] Món lớn dựng trong thời gian chấp nhận được, SketchUp không treo.
- [ ] Xóa món qua giao diện, model sạch, không sót tấm.
