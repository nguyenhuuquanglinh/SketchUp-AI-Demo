import { useState } from 'react'
import { api } from '../api/client'
import { isBedType } from '../types'
import type { DesignOption, Room } from '../types'
import { ElevationView } from './ElevationView'

interface Props {
  /** Chọn một phương án: nó thành thiết kế đang làm (bản nháp chưa lưu). */
  onPick: (option: DesignOption) => void
}

type RoomKey = keyof Room

const FIELDS: { key: RoomKey; label: string; placeholder: string }[] = [
  { key: 'wall_length', label: 'Tường dài (mm) *', placeholder: '2400' },
  { key: 'ceiling_height', label: 'Trần cao (mm)', placeholder: '2700' },
  { key: 'max_depth', label: 'Sâu tối đa (mm)', placeholder: '600' },
]

/** Ô trống thì bỏ qua; còn lại gửi số để server kiểm (báo lỗi theo ô). */
function toRoom(values: Record<RoomKey, string>): Room {
  const room: Partial<Record<RoomKey, number>> = {}
  for (const { key } of FIELDS) {
    const text = values[key].trim()
    if (text !== '') room[key] = Number(text)
  }
  return room as Room
}

function sizeText(option: DesignOption) {
  const b = option.bounds_mm
  if (!b) return ''
  const [w, d, h] = b.max.map((v, i) => Math.round(v - b.min[i]))
  return `${w} × ${d} × ${h} mm (rộng × sâu × cao)`
}

/** Nhập kích thước chỗ đặt + mô tả → AI gợi ý tối đa 3 phương án để chọn. Không lưu, không dựng. */
export function OptionsPicker({ onPick }: Props) {
  const [prompt, setPrompt] = useState('')
  const [values, setValues] = useState<Record<RoomKey, string>>({ wall_length: '', ceiling_height: '', max_depth: '' })
  const [busy, setBusy] = useState(false)
  const [options, setOptions] = useState<DesignOption[]>([])
  const [note, setNote] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [fieldErrors, setFieldErrors] = useState<Record<string, string>>({})

  const suggest = async () => {
    setBusy(true)
    setError(null)
    setFieldErrors({})
    const r = await api.designOptions(prompt.trim(), toRoom(values))
    setBusy(false)
    if (!r.ok) {
      setOptions([])
      setNote('')
      setFieldErrors(r.fieldErrors ?? {})
      setError(r.fieldErrors ? 'Kiểm tra các ô báo lỗi.' : r.errors.join('\n'))
      return
    }
    setOptions(r.data.options)
    setNote(r.data.note)
  }

  return (
    <section className="card options-picker">
      <h2>Gợi ý phương án theo phòng</h2>
      <textarea
        value={prompt}
        rows={2}
        aria-label="Mô tả đồ cần thiết kế"
        placeholder="Ví dụ: tủ áo cho phòng ngủ vợ chồng, cần chỗ treo đồ dài"
        onChange={(e) => setPrompt(e.target.value)}
      />
      <div className="row room-fields">
        {FIELDS.map((f) => (
          <label key={f.key} className="field">
            <span>{f.label}</span>
            <input
              type="number"
              min={1}
              value={values[f.key]}
              placeholder={f.placeholder}
              onChange={(e) => setValues({ ...values, [f.key]: e.target.value })}
            />
            {fieldErrors[`room.${f.key}`] && (
              <span className="error-text field-error">{fieldErrors[`room.${f.key}`]}</span>
            )}
          </label>
        ))}
      </div>
      <button className="primary" disabled={busy || !prompt.trim()} onClick={suggest}>
        {busy ? 'Đang gợi ý…' : 'Gợi ý phương án'}
      </button>
      {error && <p className="error-text">{error}</p>}
      {note && <p className="notes">{note}</p>}
      {options.length > 0 && (
        <div className="option-cards">
          {options.map((o, i) => (
            <article key={`${i}-${o.title}`} className="option-card">
              <h3>{o.title}</h3>
              <p className="muted">{o.reason}</p>
              {o.panels.length > 0 && <ElevationView panels={o.panels} side={isBedType(o.spec.type)} />}
              <p>{sizeText(o)}</p>
              {o.spec.notes && o.spec.notes.length > 0 && (
                <ul className="notes">
                  {o.spec.notes.map((n, j) => (
                    <li key={`${j}-${n}`}>{n}</li>
                  ))}
                </ul>
              )}
              <button onClick={() => onPick(o)}>Chọn</button>
            </article>
          ))}
        </div>
      )}
    </section>
  )
}
