import { useEffect, useState } from 'react'
import { api } from '../api/client'
import type { BuiltItem, CatalogEntry } from '../types'

interface Props {
  connected: boolean
  catalog: CatalogEntry[]
  /** Tăng lên để tải lại (sau khi dựng). */
  reloadKey: number
}

/** Các món nội thất do extension dựng trong model SketchUp đang mở. */
export function BuiltFurniture({ connected, catalog, reloadKey }: Props) {
  const [items, setItems] = useState<BuiltItem[]>([])
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    if (!connected) return
    let cancelled = false
    api.listBuilt().then((r) => {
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
  }, [connected, reloadKey])

  if (!connected) return null

  const remove = async (item: BuiltItem) => {
    if (!window.confirm(`Xóa "${item.name}" khỏi model SketchUp?`)) return
    const r = await api.deleteBuilt(item.persistent_id)
    if (r.ok) setItems((list) => list.filter((x) => x.persistent_id !== item.persistent_id))
    else setError(r.errors.join('\n'))
  }

  const label = (type: string) => catalog.find((c) => c.type === type)?.label ?? type

  return (
    <section className="card">
      <h2>Đã dựng trong SketchUp</h2>
      {error && <p className="error-text">{error}</p>}
      {items.length === 0 && !error && <p className="muted">Model chưa có món nào do AI dựng.</p>}
      <ul className="list">
        {items.map((item) => (
          <li key={item.persistent_id}>
            <span className="list-main">
              <strong>{item.name}</strong>
              <span className="muted">
                {label(item.type)} · {item.size_mm.map(Math.round).join(' × ')} mm
              </span>
            </span>
            <button className="icon" title="Xóa khỏi model" onClick={() => remove(item)}>
              ✕
            </button>
          </li>
        ))}
      </ul>
    </section>
  )
}
