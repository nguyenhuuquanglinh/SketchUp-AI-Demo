import { useState } from 'react'
import { api, type ExportFormat } from '../api/client'
import { saveBlob } from '../download'

interface Props {
  /** SketchUp đã kết nối (cầu nối bật, đúng token). */
  connected: boolean
  /** Tên dùng đặt tên file khi chưa lưu thiết kế. */
  name?: string
  /** Thiết kế đã lưu: server lấy tên đã lưu. */
  designId?: number
}

const BUTTONS: { format: ExportFormat; label: string }[] = [
  { format: 'skp', label: 'Xuất .skp' },
  { format: 'dae', label: 'Xuất .dae' },
  { format: 'png', label: 'Xuất ảnh' },
]

export const EXPORT_HINT_DISCONNECTED =
  'Cần kết nối SketchUp để xuất file: mở SketchUp, bật cầu nối (Extensions → AI Furniture).'

/** Xuất toàn bộ model đang mở trong SketchUp qua cầu nối, tải file về trình duyệt. */
export function ExportButtons({ connected, name, designId }: Props) {
  const [busy, setBusy] = useState<ExportFormat | null>(null)
  const [errors, setErrors] = useState<string[]>([])
  const [done, setDone] = useState<string | null>(null)

  async function run(format: ExportFormat) {
    setBusy(format)
    setErrors([])
    setDone(null)
    const r = await api.exportModel(format, name, designId)
    setBusy(null)
    if (!r.ok) {
      setErrors(r.errors)
      return
    }
    saveBlob(r.data.blob, r.data.filename)
    setDone(r.data.filename)
  }

  return (
    <div className="export-buttons">
      <div className="row">
        {BUTTONS.map((b) => (
          <button
            key={b.format}
            disabled={!connected || busy !== null}
            title={connected ? 'Xuất toàn bộ model đang mở trong SketchUp' : EXPORT_HINT_DISCONNECTED}
            onClick={() => run(b.format)}
          >
            {busy === b.format ? 'Đang xuất…' : b.label}
          </button>
        ))}
      </div>
      {connected ? (
        <p className="muted">Xuất toàn bộ model đang mở trong SketchUp — dựng món đồ trước.</p>
      ) : (
        <p className="muted">{EXPORT_HINT_DISCONNECTED}</p>
      )}
      {done && <p className="muted">Đã tải về {done}</p>}
      {errors.length > 0 && (
        <ul className="errors">
          {errors.map((e) => (
            <li key={e}>{e}</li>
          ))}
        </ul>
      )}
    </div>
  )
}
