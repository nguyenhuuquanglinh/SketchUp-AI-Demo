import { useState } from 'react'
import { api } from '../api/client'
import { formatValue, specDiff } from '../specDiff'
import type { FurnitureSpec, ViewReviewResult } from '../types'

interface Props {
  /** SketchUp đã kết nối (cầu nối bật, đúng token). */
  connected: boolean
  spec: FurnitureSpec | null
  /** Xem trước hợp lệ: chỉ hỏi AI khi spec hiện tại đúng. */
  specValid: boolean
  designId?: number
  /** Nạp spec đề xuất vào form (không lưu, không dựng). */
  onApply: (spec: FurnitureSpec) => void
}

export const NOTE_MAX = 500
export const REVIEW_HINT_DISCONNECTED =
  'Cần kết nối SketchUp để chụp khung nhìn: mở SketchUp, bật cầu nối (Extensions → AI Furniture), dựng món đồ trước.'

/** Chụp khung nhìn SketchUp, gửi AI cùng spec đang mở; xem đề xuất rồi Áp dụng / Bỏ qua. */
export function ViewReview({ connected, spec, specValid, designId, onApply }: Props) {
  const [note, setNote] = useState('')
  const [busy, setBusy] = useState(false)
  const [errors, setErrors] = useState<string[]>([])
  /** Đề xuất kèm spec đã gửi: form đổi (sửa tay, mở thiết kế khác…) thì đề xuất cũ không còn hiện. */
  const [answer, setAnswer] = useState<{ sent: FurnitureSpec; result: ViewReviewResult } | null>(null)
  const result = answer && answer.sent === spec ? answer.result : null
  const setResult = (r: ViewReviewResult | null) => setAnswer(r && spec ? { sent: spec, result: r } : null)

  const blocker = !connected ? REVIEW_HINT_DISCONNECTED : !spec || !specValid ? 'Spec chưa hợp lệ' : undefined

  async function ask() {
    if (!spec || blocker) return
    setBusy(true)
    setErrors([])
    setResult(null)
    const r = await api.reviewView(spec, note, designId)
    setBusy(false)
    if (!r.ok) return setErrors(r.errors)
    setResult(r.data)
  }

  const changes = result ? specDiff(result.current, result.spec) : []

  return (
    <section className="card view-review">
      <h2>Chụp và hỏi AI</h2>
      <p className="muted">
        Chụp khung nhìn SketchUp hiện tại, gửi cho AI cùng thiết kế đang mở để nhận đề xuất sửa thông số.
      </p>
      <textarea
        aria-label="Ghi chú cho AI"
        value={note}
        rows={2}
        maxLength={NOTE_MAX}
        placeholder="Ghi chú (không bắt buộc), vd: tủ trông thấp so với trần"
        onChange={(e) => setNote(e.target.value)}
      />
      <div className="row">
        <button className="primary" disabled={busy || blocker !== undefined} title={blocker} onClick={ask}>
          {busy ? 'Đang chụp và hỏi AI…' : 'Chụp và hỏi AI'}
        </button>
        <span className="muted">
          {note.length}/{NOTE_MAX}
        </span>
      </div>
      {!connected && <p className="muted">{REVIEW_HINT_DISCONNECTED}</p>}
      {errors.length > 0 && (
        <ul className="errors">
          {errors.map((e) => (
            <li key={e}>{e}</li>
          ))}
        </ul>
      )}
      {result && (
        <div className="review-result">
          <img
            className="review-shot"
            src={`data:image/png;base64,${result.image_base64}`}
            alt="Ảnh chụp khung nhìn SketchUp đã gửi AI"
          />
          {/* Văn bản thường từ AI: React tự escape, không render HTML. */}
          <p className="review-explanation">{result.explanation || 'AI không ghi giải thích.'}</p>
          {changes.length === 0 ? (
            <p className="muted">AI không đề xuất thay đổi nào.</p>
          ) : (
            <table className="review-changes">
              <thead>
                <tr>
                  <th>Trường</th>
                  <th>Hiện tại</th>
                  <th>Đề xuất</th>
                </tr>
              </thead>
              <tbody>
                {changes.map((c) => (
                  <tr key={c.path}>
                    <td>
                      <code>{c.path}</code>
                    </td>
                    <td>{formatValue(c.before)}</td>
                    <td>{formatValue(c.after)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
          <div className="row">
            <button
              className="primary"
              disabled={changes.length === 0}
              onClick={() => {
                onApply(result.spec)
                setResult(null)
              }}
            >
              Áp dụng
            </button>
            <button onClick={() => setResult(null)}>Bỏ qua</button>
          </div>
          <p className="muted">Áp dụng chỉ nạp thông số vào form và xem trước: chưa lưu, chưa dựng trong SketchUp.</p>
        </div>
      )}
    </section>
  )
}
