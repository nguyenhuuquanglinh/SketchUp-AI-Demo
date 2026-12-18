import { Component, type ReactNode } from 'react'

export const NO_WEBGL = 'Trình duyệt không hiển thị được 3D (WebGL). Dùng tab "Hình chiếu & chi tiết" để xem món đồ.'

/**
 * Bọc tab 3D: không tạo được WebGL, lỗi khi vẽ, hoặc tải chunk 3D lỗi → báo tiếng Việt
 * thay vì làm hỏng cả trang (AS-7.10). Nằm ngoài chunk 3D để bắt được cả lỗi tải chunk.
 */
export class View3DBoundary extends Component<{ children: ReactNode }, { failed: boolean }> {
  state = { failed: false }

  static getDerivedStateFromError() {
    return { failed: true }
  }

  render() {
    return this.state.failed ? <p className="error-text preview-3d-error">{NO_WEBGL}</p> : this.props.children
  }
}
