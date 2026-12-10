import { useState } from 'react'
import type { Workshop } from '../types'
import { WorkshopForm } from './WorkshopForm'

interface Props {
  workshops: Workshop[]
  active: Workshop | null
  onSwitch: (id: number) => void
  /** Gọi sau khi tạo / sửa / xoá để App tải lại danh sách xưởng. */
  onChanged: () => Promise<void> | void
  onClose: () => void
}

type Mode = { kind: 'list' } | { kind: 'create' } | { kind: 'edit'; workshop: Workshop }

/** Trang quản lý xưởng: danh sách, chọn dùng, tạo (điền sẵn từ xưởng đang dùng), sửa. */
export function WorkshopManager({ workshops, active, onSwitch, onChanged, onClose }: Props) {
  const [mode, setMode] = useState<Mode>({ kind: 'list' })

  const saved = async () => {
    await onChanged()
    setMode({ kind: 'list' })
  }

  if (mode.kind !== 'list' && active) {
    return (
      <WorkshopForm
        key={mode.kind === 'edit' ? mode.workshop.id : 'new'}
        editing={mode.kind === 'edit' ? mode.workshop : null}
        template={active}
        onSaved={saved}
        onCancel={() => setMode({ kind: 'list' })}
      />
    )
  }

  return (
    <section className="card workshop-manager">
      <div className="section-row">
        <h2>Quản lý xưởng</h2>
        <button onClick={onClose}>Đóng</button>
      </div>
      <p className="muted">
        Xưởng đang dùng quyết định vật liệu và thông số của thiết kế mới, bảng cắt và gợi ý của AI. Thiết kế đã lưu giữ
        thông số lúc tạo.
      </p>
      <ul className="list workshop-list">
        {workshops.map((w) => (
          <li key={w.id} className={w.is_active ? 'selected' : undefined}>
            <div className="list-main">
              <strong>
                {w.name} {w.is_active && <span className="badge">Đang dùng</span>}
              </strong>
              <span className="muted">
                {w.materials.map((m) => m.name).join(', ')} · khe cánh {w.door_gap} mm · {w.design_count} thiết kế
              </span>
            </div>
            <div className="row">
              {!w.is_active && <button onClick={() => onSwitch(w.id)}>Dùng xưởng này</button>}
              <button onClick={() => setMode({ kind: 'edit', workshop: w })}>Sửa</button>
            </div>
          </li>
        ))}
      </ul>
      <button disabled={!active} onClick={() => setMode({ kind: 'create' })}>
        + Xưởng mới
      </button>
    </section>
  )
}
