# 03 – Cầu nối TCP và luồng chính

## Ràng buộc

SketchUp Ruby API **chỉ an toàn khi gọi từ luồng chính** (luồng giao diện). Gọi từ thread khác có thể làm treo hoặc crash SketchUp. Cầu nối lại phải chờ lệnh qua mạng, nên không thể dùng vòng lặp chặn hay thread riêng để xử lý lệnh.

## Cách dự án giải quyết

| API | Dùng ở | Việc |
|---|---|---|
| `UI.start_timer(0.1, true) { ... }` | `bridge/controller.rb:27` | Cứ 0,1 giây gọi `server.poll` trên luồng chính |
| `UI.stop_timer(id)` | `bridge/controller.rb:35` | Dừng khi tắt cầu nối |

`bridge/server.rb` là TCP server **không chặn**: mỗi lần `poll` nó nhận kết nối mới, đọc phần dữ liệu đang có, đủ một dòng JSON thì chạy lệnh ngay rồi trả lời và đóng kết nối. Mọi lệnh vì thế chạy trên luồng chính, dùng API thoải mái.

```
api (Docker) ──TCP 127.0.0.1:9876──► Server (non-blocking socket)
                                         ▲
                     UI.start_timer 0.1s ┘ poll → CommandRouter → Commands (gọi API)
```

## Hệ quả

- Lệnh chạy lâu (dựng món đồ rất nhiều tấm) sẽ làm SketchUp đơ trong lúc chạy. Server phía `api` đặt `read_timeout` 60 giây.
- Lỗi trong timer bị bắt ở `poll_safely` và in ra Ruby Console, không hiện hộp thoại lặp đi lặp lại.
- Thêm lệnh mới: class trong `bridge/commands.rb`, đưa vào `Commands::ALL`. Lệnh nhận `model` từ `Sketchup.active_model`, không tự gọi lại.

sketchup-mcp2 (công cụ dev, cổng 9877) dùng cùng cách: TCP server trong SketchUp, lệnh chạy trên luồng giao diện.
