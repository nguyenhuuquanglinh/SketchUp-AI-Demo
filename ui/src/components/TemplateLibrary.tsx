import { useEffect, useState } from 'react'
import { api } from '../api/client'
import type { CatalogEntry, Design, DesignSummary, Workshop } from '../types'

interface Props {
  catalog: CatalogEntry[]
  workshops: Workshop[]
  /** Xưởng đang dùng: thư viện mặc định chỉ hiện mẫu của xưởng này. */
  activeWorkshopId?: number
  /** Tăng lên để tải lại (sau khi lưu mẫu / dùng mẫu). */
  reloadKey: number
  currentId?: number
  onOpen: (id: number) => void
  onUse: (id: number) => void
  onRenamed: (design: Design) => void
  onDeleted: (id: number) => void
}

/** Thư viện mẫu: tách khỏi thiết kế thường; lọc xưởng, loại, tên; đổi tên, xoá, dùng mẫu. */
export function TemplateLibrary({ catalog, workshops, activeWorkshopId, reloadKey, currentId, onOpen, onUse, onRenamed, onDeleted }: Props) {
  /** undefined = xưởng đang dùng. */
  const [workshopId, setWorkshopId] = useState<number | undefined>(undefined)
  const [type, setType] = useState('')
  const [query, setQuery] = useState('')
  const [items, setItems] = useState<DesignSummary[]>([])
  const [error, setError] = useState<string | null>(null)
  const [renaming, setRenaming] = useState<{ id: number; name: string } | null>(null)
  const [deleting, setDeleting] = useState<number | null>(null)
  const [busy, setBusy] = useState(false)

  // Xưởng đang lọc bị xoá → quay về lựa chọn mặc định ("Xưởng đang dùng") thay vì giữ danh sách rỗng.
  const selectedId = workshopId !== undefined && workshops.some((w) => w.id === workshopId) ? workshopId : undefined
  const shownWorkshop = selectedId ?? activeWorkshopId

  useEffect(() => {
    if (shownWorkshop === undefined) return
    let cancelled = false
    // Chờ người dùng gõ xong tên rồi mới tìm.
    const timer = setTimeout(async () => {
      const r = await api.listTemplates({ workshopId: shownWorkshop, type, q: query })
      if (cancelled) return
      if (r.ok) {
        setItems(r.data)
        setError(null)
      } else {
        setError(r.errors.join('\n'))
      }
    }, 250)
    return () => {
      cancelled = true
      clearTimeout(timer)
    }
  }, [shownWorkshop, type, query, reloadKey])

  const label = (t: string) => catalog.find((c) => c.type === t)?.label ?? t

  const rename = async () => {
    if (!renaming) return
    const name = renaming.name.trim()
    if (!name) return setError('Tên mẫu không được để trống')
    setBusy(true)
    const r = await api.updateDesign(renaming.id, { name })
    setBusy(false)
    if (!r.ok) return setError(r.errors.join('\n'))
    setItems((list) => list.map((d) => (d.id === r.data.id ? { ...d, name: r.data.name } : d)))
    setRenaming(null)
    setError(null)
    onRenamed(r.data)
  }

  const remove = async (id: number) => {
    setBusy(true)
    const r = await api.deleteDesign(id)
    setBusy(false)
    if (!r.ok) return setError(r.errors.join('\n'))
    setItems((list) => list.filter((d) => d.id !== id))
    setDeleting(null)
    onDeleted(id)
  }

  return (
    <section className="card template-library">
      <h2>Thư viện mẫu</h2>
      <div className="template-filters">
        <select
          aria-label="Xưởng"
          value={selectedId ?? ''}
          onChange={(e) => setWorkshopId(e.target.value === '' ? undefined : Number(e.target.value))}
        >
          <option value="">Xưởng đang dùng</option>
          {workshops
            .filter((w) => w.id !== activeWorkshopId)
            .map((w) => (
              <option key={w.id} value={w.id}>
                {w.name}
              </option>
            ))}
        </select>
        <select aria-label="Loại" value={type} onChange={(e) => setType(e.target.value)}>
          <option value="">Mọi loại</option>
          {catalog.map((c) => (
            <option key={c.type} value={c.type}>
              {c.label}
            </option>
          ))}
        </select>
        <input aria-label="Tìm tên mẫu" placeholder="Tìm tên mẫu" value={query} onChange={(e) => setQuery(e.target.value)} />
      </div>
      {error && <p className="error-text">{error}</p>}
      {items.length === 0 && !error && <p className="muted">Chưa có mẫu nào khớp.</p>}
      <ul className="list">
        {items.map((d) => (
          <li key={d.id} className={currentId === d.id ? 'selected' : ''}>
            {renaming?.id === d.id ? (
              <div className="rename">
                <input
                  aria-label="Tên mới"
                  value={renaming.name}
                  onChange={(e) => setRenaming({ ...renaming, name: e.target.value })}
                  onKeyDown={(e) => e.key === 'Enter' && void rename()}
                  autoFocus
                />
                <button disabled={busy} onClick={() => void rename()}>
                  Lưu tên
                </button>
                <button disabled={busy} onClick={() => setRenaming(null)}>
                  Huỷ
                </button>
              </div>
            ) : (
              <>
                <button className="list-main" onClick={() => onOpen(d.id)} title="Xem mẫu">
                  <strong>{d.name}</strong>
                  <span className="muted">{label(d.furniture_type)}</span>
                </button>
                <div className="template-actions">
                  <button disabled={busy} onClick={() => onUse(d.id)}>
                    Dùng mẫu này
                  </button>
                  <button disabled={busy} onClick={() => setRenaming({ id: d.id, name: d.name })}>
                    Đổi tên
                  </button>
                  <button className="icon" title="Xoá mẫu" disabled={busy} onClick={() => setDeleting(d.id)}>
                    ✕
                  </button>
                </div>
              </>
            )}
            {deleting === d.id && (
              <div className="delete-confirm">
                <p>Xoá mẫu "{d.name}"? Thiết kế đã tạo từ mẫu này vẫn giữ nguyên.</p>
                <div className="row">
                  <button className="danger" disabled={busy} onClick={() => void remove(d.id)}>
                    Xoá mẫu
                  </button>
                  <button disabled={busy} onClick={() => setDeleting(null)}>
                    Huỷ
                  </button>
                </div>
              </div>
            )}
          </li>
        ))}
      </ul>
    </section>
  )
}
