import { useState } from 'react'
import { api } from '../api/client'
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

/** Trang quản lý xưởng: danh sách, chọn dùng, tạo (điền sẵn từ xưởng đang dùng), sửa, xoá kèm chuyển thiết kế. */
export function WorkshopManager({ workshops, active, onSwitch, onChanged, onClose }: Props) {
  const [mode, setMode] = useState<Mode>({ kind: 'list' })
  /** Xưởng đang mở hộp xác nhận xoá. */
  const [deleting, setDeleting] = useState<{ id: number; moveTo: number | null; error: string | null } | null>(null)
  const [busy, setBusy] = useState(false)

  const startDelete = (w: Workshop) => {
    const target = workshops.find((o) => o.id !== w.id)
    setDeleting({ id: w.id, moveTo: w.design_count > 0 ? (target?.id ?? null) : null, error: null })
  }

  const confirmDelete = async (w: Workshop) => {
    if (!deleting) return
    setBusy(true)
    const r = await api.deleteWorkshop(w.id, w.design_count > 0 ? (deleting.moveTo ?? undefined) : undefined)
    setBusy(false)
    if (!r.ok) return setDeleting({ ...deleting, error: r.errors.join('\n') })
    setDeleting(null)
    await onChanged()
  }

  const deleteBlocker = (w: Workshop) =>
    workshops.length <= 1
      ? 'Không xoá được xưởng cuối cùng'
      : w.is_active
        ? 'Đang dùng xưởng này, hãy chọn xưởng khác trước khi xoá'
        : undefined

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
              <button disabled={deleteBlocker(w) !== undefined} title={deleteBlocker(w)} onClick={() => startDelete(w)}>
                Xoá
              </button>
            </div>
            {w.is_active && workshops.length > 1 && <p className="muted hint">Chọn xưởng khác trước khi xoá</p>}
            {deleting?.id === w.id && (
              <div className="delete-confirm">
                {w.design_count > 0 ? (
                  <label className="field">
                    <span>Chuyển {w.design_count} thiết kế sang</span>
                    <select
                      value={deleting.moveTo ?? ''}
                      onChange={(e) => setDeleting({ ...deleting, moveTo: Number(e.target.value), error: null })}
                    >
                      {workshops
                        .filter((o) => o.id !== w.id)
                        .map((o) => (
                          <option key={o.id} value={o.id}>
                            {o.name}
                          </option>
                        ))}
                    </select>
                  </label>
                ) : (
                  <p>Xoá xưởng "{w.name}"? Xưởng chưa có thiết kế nào.</p>
                )}
                <div className="row">
                  <button className="danger" disabled={busy} onClick={() => confirmDelete(w)}>
                    Xoá xưởng
                  </button>
                  <button disabled={busy} onClick={() => setDeleting(null)}>
                    Huỷ
                  </button>
                </div>
                {deleting.error && <p className="error-text">{deleting.error}</p>}
              </div>
            )}
          </li>
        ))}
      </ul>
      <button disabled={!active} onClick={() => setMode({ kind: 'create' })}>
        + Xưởng mới
      </button>
    </section>
  )
}
