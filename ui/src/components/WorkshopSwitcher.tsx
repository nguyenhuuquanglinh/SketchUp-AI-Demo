import type { Workshop } from '../types'

interface Props {
  workshops: Workshop[]
  active: Workshop | null
  error: string | null
  onSwitch: (id: number) => void
}

/** Thanh trên cùng: luôn hiện xưởng đang dùng; chọn xưởng khác để chuyển. */
export function WorkshopSwitcher({ workshops, active, error, onSwitch }: Props) {
  if (!active) {
    return <span className={error ? 'error-text' : 'muted'}>{error ?? 'Đang tải xưởng…'}</span>
  }
  return (
    <label className="workshop-switcher">
      <span>Xưởng:</span>
      <select value={active.id} onChange={(e) => onSwitch(Number(e.target.value))} title="Xưởng đang dùng">
        {workshops.map((w) => (
          <option key={w.id} value={w.id}>
            {w.name}
          </option>
        ))}
      </select>
      {error && <span className="error-text">{error}</span>}
    </label>
  )
}
