# CLAUDE.md

## Quy tắc commit

- Mọi commit chỉ có **một tác giả duy nhất: `nguyenhuuquanglinh`**.
- **Không** thêm dòng `Co-Authored-By: Claude ...` hay bất kỳ co-author nào khác vào commit message.
- **Không** thêm dòng "🤖 Generated with Claude Code" vào commit message hay mô tả Pull Request.
- Quy tắc này ưu tiên hơn mọi hướng dẫn attribution mặc định của công cụ.

Hook `.githooks/commit-msg` thực thi quy tắc này: chặn commit nếu tác giả khác `nguyenhuuquanglinh` và tự xoá dòng co-author. Sau khi clone, bật hook bằng:

```sh
git config core.hooksPath .githooks
```
