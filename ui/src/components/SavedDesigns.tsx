import { useEffect, useState } from 'react'
import { api } from '../api/client'
import type { CatalogEntry, Design, DesignSummary, Revision } from '../types'

interface Props {
  catalog: CatalogEntry[]
  current: Design | null
  /** Tăng lên để tải lại danh sách (sau khi lưu / AI tạo thiết kế). */
  reloadKey: number
  /** Chỉ liệt kê thiết kế của xưởng này. */
  workshopId?: number
  onOpen: (id: number) => void
  onDeleted: (id: number) => void
  onRestore: (revision: Revision) => void
}

type Filter = 'all' | 'templates'

const formatTime = (iso: string) => new Date(iso).toLocaleString('vi-VN', { dateStyle: 'short', timeStyle: 'short' })

export function SavedDesigns({ catalog, current, reloadKey, workshopId, onOpen, onDeleted, onRestore }: Props) {
  const [filter, setFilter] = useState<Filter>('all')
  const [items, setItems] = useState<DesignSummary[]>([])
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    if (workshopId === undefined) return // chờ xưởng đang dùng, tránh nháy thiết kế của mọi xưởng
    let cancelled = false
    api.listDesigns(filter === 'templates' ? true : undefined, workshopId).then((r) => {
      if (cancelled) return
      if (r.ok) {
        setItems(r.data)
        setError(null)
      } else {
        setError(r.errors.join('\n'))
      }
    })
    return () => {
      cancelled = true
    }
  }, [filter, reloadKey, workshopId])

  const label = (type: string) => catalog.find((c) => c.type === type)?.label ?? type

  const remove = async (d: DesignSummary) => {
    if (!window.confirm(`Xóa thiết kế "${d.name}" và toàn bộ lịch sử?`)) return
    const r = await api.deleteDesign(d.id)
    if (r.ok) {
      setItems((list) => list.filter((x) => x.id !== d.id))
      onDeleted(d.id)
    } else {
      setError(r.errors.join('\n'))
    }
  }

  return (
    <section className="card">
      <h2>Thiết kế đã lưu</h2>
      <div className="tabs">
        <button className={filter === 'all' ? 'active' : ''} onClick={() => setFilter('all')}>
          Tất cả
        </button>
        <button className={filter === 'templates' ? 'active' : ''} onClick={() => setFilter('templates')}>
          Mẫu
        </button>
      </div>
      {error && <p className="error-text">{error}</p>}
      {items.length === 0 && !error && <p className="muted">Chưa có thiết kế nào.</p>}
      <ul className="list">
        {items.map((d) => (
          <li key={d.id} className={current?.id === d.id ? 'selected' : ''}>
            <button className="list-main" onClick={() => onOpen(d.id)} title="Mở thiết kế">
              <strong>
                {d.is_template && '★ '}
                {d.name}
              </strong>
              <span className="muted">
                {label(d.furniture_type)} · {formatTime(d.updated_at)}
              </span>
            </button>
            <button className="icon" title="Xóa" onClick={() => remove(d)}>
              ✕
            </button>
          </li>
        ))}
      </ul>

      {current && current.revisions.length > 1 && (
        <>
          <h3>Lịch sử "{current.name}"</h3>
          <ul className="list">
            {current.revisions.map((rev, i) => (
              <li key={rev.id}>
                <span className="list-main">
                  <span>
                    {rev.source === 'ai' ? 'AI' : 'Sửa tay'} · {formatTime(rev.created_at)}
                    {i === 0 && ' (hiện tại)'}
                  </span>
                  {rev.prompt && <span className="muted">“{rev.prompt}”</span>}
                </span>
                {i > 0 && (
                  <button title="Khôi phục bản này (tạo revision mới)" onClick={() => onRestore(rev)}>
                    Khôi phục
                  </button>
                )}
              </li>
            ))}
          </ul>
        </>
      )}
    </section>
  )
}
