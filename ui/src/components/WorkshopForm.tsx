import { useState } from 'react'
import { api } from '../api/client'
import type { Workshop, WorkshopInput, WorkshopMaterial } from '../types'

interface Props {
  /** Xưởng đang sửa; null = tạo mới (điền sẵn từ `template`). */
  editing: Workshop | null
  template: WorkshopInput
  onSaved: () => void
  onCancel: () => void
}

const SLIDE_LENGTHS = Array.from({ length: 9 }, (_, i) => 250 + i * 50)

const blankMaterial = (): WorkshopMaterial => ({
  name: '',
  color: '#F2F0EB',
  thickness: 17,
  sheet_length: 2440,
  sheet_width: 1220,
  is_default: false,
  note: '',
})

const toInput = (w: Workshop | WorkshopInput): WorkshopInput => ({
  name: w.name,
  materials: w.materials.map((m) => ({ ...m, note: m.note ?? '' })),
  back_thickness: w.back_thickness,
  door_gap: w.door_gap,
  drawer_slide_gap: w.drawer_slide_gap,
  drawer_slide_length: w.drawer_slide_length,
  edge_banding: w.edge_banding,
})

/** Form tạo / sửa xưởng. Lỗi từ backend hiện ngay dưới ô có tên trường tương ứng. */
export function WorkshopForm({ editing, template, onSaved, onCancel }: Props) {
  const [form, setForm] = useState<WorkshopInput>(() =>
    editing ? toInput(editing) : { ...toInput(template), name: '' },
  )
  const [fieldErrors, setFieldErrors] = useState<Record<string, string>>({})
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  const set = (patch: Partial<WorkshopInput>) => setForm({ ...form, ...patch })
  const setMaterial = (i: number, patch: Partial<WorkshopMaterial>) =>
    set({ materials: form.materials.map((m, j) => (j === i ? { ...m, ...patch } : m)) })
  const setDefault = (i: number) => set({ materials: form.materials.map((m, j) => ({ ...m, is_default: j === i })) })
  const removeMaterial = (i: number) => set({ materials: form.materials.filter((_, j) => j !== i) })

  const save = async () => {
    setSaving(true)
    const r = editing ? await api.updateWorkshop(editing.id, form) : await api.createWorkshop(form)
    setSaving(false)
    if (r.ok) return onSaved()
    setFieldErrors(r.fieldErrors ?? {})
    setError(r.fieldErrors ? 'Chưa lưu được: kiểm tra các ô báo lỗi.' : r.errors.join('\n'))
  }

  const err = (key: string) => fieldErrors[key] && <span className="error-text field-error">{fieldErrors[key]}</span>
  const num = (label: string, key: 'back_thickness' | 'door_gap' | 'drawer_slide_gap') => (
    <label className="field">
      <span>{label}</span>
      <input type="number" value={form[key]} onChange={(e) => set({ [key]: Number(e.target.value) } as Partial<WorkshopInput>)} />
      {err(key)}
    </label>
  )

  return (
    <section className="card workshop-form">
      <h2>{editing ? `Sửa xưởng: ${editing.name}` : 'Xưởng mới'}</h2>
      {editing && editing.design_count > 0 && (
        <p className="muted">Sửa xưởng không làm đổi {editing.design_count} thiết kế đã lưu (chúng giữ thông số lúc tạo).</p>
      )}

      <div className="grid">
        <label className="field">
          <span>Tên xưởng</span>
          <input value={form.name} onChange={(e) => set({ name: e.target.value })} />
          {err('name')}
        </label>
        {num('Dày hậu (mm)', 'back_thickness')}
        {num('Khe hở cánh (mm)', 'door_gap')}
        {num('Khe ray hộc kéo (mm)', 'drawer_slide_gap')}
        <label className="field">
          <span>Chiều dài ray (mm)</span>
          <select value={form.drawer_slide_length} onChange={(e) => set({ drawer_slide_length: Number(e.target.value) })}>
            {SLIDE_LENGTHS.map((v) => (
              <option key={v} value={v}>
                {v}
              </option>
            ))}
          </select>
          {err('drawer_slide_length')}
        </label>
        <label className="field">
          <span>Dán cạnh</span>
          <input value="Dán cạnh lộ" readOnly title="Hiện chỉ hỗ trợ một kiểu dán cạnh" />
          {err('edge_banding')}
        </label>
      </div>

      <h3>Vật liệu</h3>
      {err('materials')}
      <table className="materials-table">
        <thead>
          <tr>
            <th>Tên</th>
            <th>Màu</th>
            <th>Dày (mm)</th>
            <th>Khổ dài (mm)</th>
            <th>Khổ rộng (mm)</th>
            <th>Ghi chú công dụng</th>
            <th>Mặc định</th>
            <th />
          </tr>
        </thead>
        <tbody>
          {form.materials.map((m, i) => {
            const k = (key: string) => `materials[${i}].${key}`
            return (
              <tr key={i}>
                <td>
                  <input aria-label={`Tên vật liệu ${i + 1}`} value={m.name} onChange={(e) => setMaterial(i, { name: e.target.value })} />
                  {err(k('name'))}
                </td>
                <td>
                  <input type="color" aria-label={`Màu vật liệu ${i + 1}`} value={m.color} onChange={(e) => setMaterial(i, { color: e.target.value.toUpperCase() })} />
                  {err(k('color'))}
                </td>
                <td>
                  <input type="number" aria-label={`Dày vật liệu ${i + 1}`} value={m.thickness} onChange={(e) => setMaterial(i, { thickness: Number(e.target.value) })} />
                  {err(k('thickness'))}
                </td>
                <td>
                  <input type="number" aria-label={`Khổ dài vật liệu ${i + 1}`} value={m.sheet_length} onChange={(e) => setMaterial(i, { sheet_length: Number(e.target.value) })} />
                  {err(k('sheet_length'))}
                </td>
                <td>
                  <input type="number" aria-label={`Khổ rộng vật liệu ${i + 1}`} value={m.sheet_width} onChange={(e) => setMaterial(i, { sheet_width: Number(e.target.value) })} />
                  {err(k('sheet_width'))}
                </td>
                <td>
                  <input aria-label={`Ghi chú vật liệu ${i + 1}`} value={m.note ?? ''} placeholder="vd chống ẩm" onChange={(e) => setMaterial(i, { note: e.target.value })} />
                  {err(k('note'))}
                </td>
                <td>
                  <input type="radio" name="default-material" aria-label={`Vật liệu ${i + 1} mặc định`} checked={m.is_default} onChange={() => setDefault(i)} />
                  {err(k('is_default'))}
                </td>
                <td>
                  <button className="icon" title="Xoá vật liệu" onClick={() => removeMaterial(i)}>
                    ✕
                  </button>
                </td>
              </tr>
            )
          })}
        </tbody>
      </table>
      <button onClick={() => set({ materials: [...form.materials, blankMaterial()] })}>+ Thêm vật liệu</button>

      {error && <p className="error-text">{error}</p>}
      <div className="row">
        <button className="primary" disabled={saving} onClick={save}>
          {editing ? 'Lưu thay đổi' : 'Tạo xưởng'}
        </button>
        <button onClick={onCancel}>Huỷ</button>
      </div>
    </section>
  )
}
