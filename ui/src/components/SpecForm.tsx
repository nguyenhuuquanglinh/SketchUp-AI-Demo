import type { BedSpec, CabinetSpec, FurnitureSpec, FurnitureType, SectionSpec } from '../types'
import { TYPE_LABELS } from '../types'

interface Props {
  spec: FurnitureSpec
  onChange: (spec: FurnitureSpec) => void
  onTypeChange: (type: FurnitureType) => void
}

function NumberField(props: { label: string; value: number; step?: number; onChange: (v: number) => void }) {
  return (
    <label className="field">
      <span>{props.label}</span>
      <input
        type="number"
        value={props.value}
        step={props.step ?? 1}
        onChange={(e) => props.onChange(Number(e.target.value))}
      />
    </label>
  )
}

const NEW_SECTION: SectionSpec = { width_ratio: 1, shelves: 2, doors: 1, drawers: 0, drawer_height: 180 }

export function SpecForm({ spec, onChange, onTypeChange }: Props) {
  const setCabinet = (patch: Partial<CabinetSpec>) => onChange({ ...spec, cabinet: { ...spec.cabinet!, ...patch } })
  const setBed = (patch: Partial<BedSpec>) => onChange({ ...spec, bed: { ...spec.bed!, ...patch } })
  const setMaterial = (patch: Partial<FurnitureSpec['material']>) =>
    onChange({ ...spec, material: { ...spec.material, ...patch } })

  const setSection = (index: number, patch: Partial<SectionSpec>) => {
    const sections = spec.cabinet!.sections.map((s, i) => (i === index ? { ...s, ...patch } : s))
    setCabinet({ sections })
  }

  return (
    <section className="card">
      <h2>Thông số</h2>
      <div className="grid">
        <label className="field">
          <span>Loại</span>
          <select value={spec.type} onChange={(e) => onTypeChange(e.target.value as FurnitureType)}>
            {Object.entries(TYPE_LABELS).map(([value, label]) => (
              <option key={value} value={value}>
                {label}
              </option>
            ))}
          </select>
        </label>
        <label className="field">
          <span>Tên</span>
          <input value={spec.name} onChange={(e) => onChange({ ...spec, name: e.target.value })} />
        </label>
      </div>

      <h3>Vật liệu</h3>
      <div className="grid">
        <label className="field">
          <span>Tên vật liệu</span>
          <input value={spec.material.name} onChange={(e) => setMaterial({ name: e.target.value })} />
        </label>
        <label className="field">
          <span>Màu</span>
          <input type="color" value={spec.material.color} onChange={(e) => setMaterial({ color: e.target.value.toUpperCase() })} />
        </label>
        <NumberField label="Dày ván (mm)" value={spec.material.thickness} onChange={(v) => setMaterial({ thickness: v })} />
        <NumberField label="Dày hậu (mm)" value={spec.material.back_thickness} onChange={(v) => setMaterial({ back_thickness: v })} />
        <NumberField label="Dày cánh (mm)" value={spec.material.door_thickness} onChange={(v) => setMaterial({ door_thickness: v })} />
      </div>

      {spec.cabinet && (
        <>
          <h3>Kích thước tủ (mm)</h3>
          <div className="grid">
            <NumberField label="Rộng" value={spec.cabinet.width} onChange={(v) => setCabinet({ width: v })} />
            <NumberField label="Cao" value={spec.cabinet.height} onChange={(v) => setCabinet({ height: v })} />
            <NumberField label="Sâu" value={spec.cabinet.depth} onChange={(v) => setCabinet({ depth: v })} />
            <NumberField label="Len chân" value={spec.cabinet.plinth_height} onChange={(v) => setCabinet({ plinth_height: v })} />
            <label className="field checkbox">
              <input
                type="checkbox"
                checked={spec.cabinet.countertop}
                onChange={(e) => setCabinet({ countertop: e.target.checked })}
              />
              <span>Mặt bàn</span>
            </label>
          </div>

          <h3>Khoang (trái → phải)</h3>
          {spec.cabinet.sections.map((s, i) => (
            <div key={i} className="section-row">
              <strong>K{i + 1}</strong>
              <NumberField label="Tỉ lệ rộng" step={0.5} value={s.width_ratio} onChange={(v) => setSection(i, { width_ratio: v })} />
              <NumberField label="Đợt" value={s.shelves} onChange={(v) => setSection(i, { shelves: v })} />
              <NumberField label="Cánh" value={s.doors} onChange={(v) => setSection(i, { doors: v })} />
              <NumberField label="Hộc kéo" value={s.drawers} onChange={(v) => setSection(i, { drawers: v })} />
              <NumberField label="Cao hộc" value={s.drawer_height} onChange={(v) => setSection(i, { drawer_height: v })} />
              <button
                className="icon"
                title="Xóa khoang"
                disabled={spec.cabinet!.sections.length <= 1}
                onClick={() => setCabinet({ sections: spec.cabinet!.sections.filter((_, j) => j !== i) })}
              >
                ✕
              </button>
            </div>
          ))}
          <button onClick={() => setCabinet({ sections: [...spec.cabinet!.sections, NEW_SECTION] })}>+ Thêm khoang</button>
        </>
      )}

      {spec.bed && (
        <>
          <h3>Giường (mm)</h3>
          <div className="grid">
            <NumberField label="Rộng nệm" value={spec.bed.mattress_width} onChange={(v) => setBed({ mattress_width: v })} />
            <NumberField label="Dài nệm" value={spec.bed.mattress_length} onChange={(v) => setBed({ mattress_length: v })} />
            <NumberField label="Cao thành" value={spec.bed.frame_height} onChange={(v) => setBed({ frame_height: v })} />
            <NumberField label="Cao đầu giường" value={spec.bed.headboard_height} onChange={(v) => setBed({ headboard_height: v })} />
            <NumberField label="Cao cuối giường" value={spec.bed.footboard_height} onChange={(v) => setBed({ footboard_height: v })} />
            <NumberField label="Số nan" value={spec.bed.slat_count} onChange={(v) => setBed({ slat_count: v })} />
            <label className="field checkbox">
              <input type="checkbox" checked={spec.bed.show_mattress} onChange={(e) => setBed({ show_mattress: e.target.checked })} />
              <span>Hiện nệm</span>
            </label>
          </div>
        </>
      )}
    </section>
  )
}
