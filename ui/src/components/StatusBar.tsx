import type { SketchupStatus } from '../hooks/useSketchupStatus'
import type { Workshop } from '../types'
import { WorkshopSwitcher } from './WorkshopSwitcher'

interface Props {
  status: SketchupStatus
  onRefresh: () => void
  workshops: Workshop[]
  activeWorkshop: Workshop | null
  workshopError: string | null
  onSwitchWorkshop: (id: number) => void
  onManageWorkshops: () => void
}

/** Dòng trạng thái trên cùng: SketchUp đã kết nối chưa. */
export function StatusBar({
  status,
  onRefresh,
  workshops,
  activeWorkshop,
  workshopError,
  onSwitchWorkshop,
  onManageWorkshops,
}: Props) {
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
      <WorkshopSwitcher workshops={workshops} active={activeWorkshop} error={workshopError} onSwitch={onSwitchWorkshop} />
      <button className="link" onClick={onManageWorkshops}>
        Quản lý xưởng
      </button>
      <span className={`dot ${connected ? 'on' : 'off'}`} aria-hidden />
      <span title={status.message}>{text}</span>
      {connected === false && status.message && <span className="muted">— {status.message}</span>}
      <button className="link" onClick={onRefresh}>
        Kiểm tra lại
      </button>
    </header>
  )
}
