import type { SketchupStatus } from '../hooks/useSketchupStatus'

interface Props {
  status: SketchupStatus
  onRefresh: () => void
}

/** Dòng trạng thái trên cùng: SketchUp đã kết nối chưa. */
export function StatusBar({ status, onRefresh }: Props) {
  const { connected } = status
  const text =
    connected === null
      ? 'Đang kiểm tra SketchUp…'
      : connected
        ? `SketchUp ${status.sketchupVersion ?? ''} đã kết nối · extension v${status.version ?? '?'}`
        : 'SketchUp chưa kết nối'

  return (
    <header className="status-bar">
      <h1>AI Furniture</h1>
      <span className={`dot ${connected ? 'on' : 'off'}`} aria-hidden />
      <span title={status.message}>{text}</span>
      {connected === false && status.message && <span className="muted">— {status.message}</span>}
      <button className="link" onClick={onRefresh}>
        Kiểm tra lại
      </button>
    </header>
  )
}
