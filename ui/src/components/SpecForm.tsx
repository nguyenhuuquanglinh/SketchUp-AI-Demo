import type { BedSpec, CabinetSpec, CatalogEntry, Design, FurnitureSpec, FurnitureType, SectionSpec, Workshop } from '../types'

interface Props {
  spec: FurnitureSpec
  catalog: CatalogEntry[]
  onChange: (spec: FurnitureSpec) => void
  onTypeChange: (type: FurnitureType) => void
  /** Xưởng đang dùng: nguồn các vật liệu để chọn cho thiết kế mới. */
  workshop: Workshop | null
  /** Thiết kế đã lưu đang mở (vật liệu chỉ đọc); null = thiết kế mới. */
  design: Design | null
  /** Vật liệu sau khi server áp thông số xưởng (từ /preview); chưa có thì dùng của spec. */
  appliedMaterial?: FurnitureSpec['material']
}

function NumberField(props: {
  label: string
  value: number
  step?: number
  min?: number
  max?: number
  onChange: (v: number) => void
}) {
  return (
    <label className="field">
      <span>{props.label}</span>
      <input
        type="number"
        value={props.value}
        step={props.step ?? 1}
        min={props.min}
        max={props.max}
        onChange={(e) => props.onChange(Number(e.target.value))}
      />
    </label>
  )
}

const NEW_SECTION: SectionSpec = { width_ratio: 1, shelves: 2, doors: 1, drawers: 0, drawer_height: 180 }

export function SpecForm({ spec, catalog, onChange, onTypeChange, workshop, design, appliedMaterial }: Props) {
  const setCabinet = (patch: Partial<CabinetSpec>) => onChange({ ...spec, cabinet: { ...spec.cabinet!, ...patch } })
  const isDesk = spec.type === 'desk'
  const setBed = (patch: Partial<BedSpec>) => onChange({ ...spec, bed: { ...spec.bed!, ...patch } })
  const material = appliedMaterial ?? spec.material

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
            {catalog.map((c) => (
              <option key={c.type} value={c.type}>
                {c.label}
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
      {design ? (
        <p className="muted material-readonly">
          Thông số lúc tạo, thuộc {design.workshop?.name ?? 'xưởng đã xóa'}
        </p>
      ) : (
        <label className="field">
          <span>Vật liệu của xưởng</span>
          <select value={spec.material.name} onChange={(e) => onChange({ ...spec, material: { ...spec.material, name: e.target.value } })}>
            {(workshop?.materials ?? []).map((m) => (
              <option key={m.name} value={m.name}>
                {m.name}
                {m.note ? ` (${m.note})` : ''}
              </option>
            ))}
          </select>
        </label>
      )}
      <p className="muted material-readonly">
        {design && `${material.name} · `}
        <span style={{ color: material.color }}>■</span> {material.color} · dày ván {material.thickness} mm · dày hậu{' '}
        {material.back_thickness} mm · dày cánh {material.door_thickness} mm · khổ {material.sheet_length} × {material.sheet_width} mm
      </p>

      {spec.cabinet && (
        <>
          <h3>{isDesk ? 'Kích thước bàn (mm)' : 'Kích thước tủ (mm)'}</h3>
          <div className="grid">
            <NumberField label="Rộng" value={spec.cabinet.width} onChange={(v) => setCabinet({ width: v })} />
            <NumberField label="Cao" value={spec.cabinet.height} onChange={(v) => setCabinet({ height: v })} />
            <NumberField label="Sâu" value={spec.cabinet.depth} onChange={(v) => setCabinet({ depth: v })} />
            {!isDesk && (
              <>
                <NumberField label="Len chân" value={spec.cabinet.plinth_height} onChange={(v) => setCabinet({ plinth_height: v })} />
                <label className="field checkbox">
                  <input
                    type="checkbox"
                    checked={spec.cabinet.countertop}
                    onChange={(e) => setCabinet({ countertop: e.target.checked })}
                  />
                  <span>Mặt bàn</span>
                </label>
              </>
            )}
          </div>

          <h3>Khoang (trái → phải)</h3>
          {spec.cabinet.sections.map((s, i) => (
            <div key={i} className="section-row">
              <strong>K{i + 1}</strong>
              {!isDesk && (
                <>
                  <NumberField label="Tỉ lệ rộng" step={0.5} value={s.width_ratio} onChange={(v) => setSection(i, { width_ratio: v })} />
                  <NumberField label="Đợt" value={s.shelves} onChange={(v) => setSection(i, { shelves: v })} />
                  <NumberField label="Cánh" value={s.doors} onChange={(v) => setSection(i, { doors: v })} />
                </>
              )}
              <NumberField
                label={isDesk ? 'Số hộc' : 'Hộc kéo'}
                min={0}
                max={isDesk ? 2 : undefined}
                value={s.drawers}
                onChange={(v) => setSection(i, { drawers: v })}
              />
              <NumberField label="Cao hộc" value={s.drawer_height} onChange={(v) => setSection(i, { drawer_height: v })} />
              {!isDesk && (
                <button
                  className="icon"
                  title="Xóa khoang"
                  disabled={spec.cabinet!.sections.length <= 1}
                  onClick={() => setCabinet({ sections: spec.cabinet!.sections.filter((_, j) => j !== i) })}
                >
                  ✕
                </button>
              )}
            </div>
          ))}
          {!isDesk && (
            <button onClick={() => setCabinet({ sections: [...spec.cabinet!.sections, NEW_SECTION] })}>+ Thêm khoang</button>
          )}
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
            {spec.type === 'bed_drawers' && (
              <NumberField label="Số ngăn kéo" min={1} max={4} value={spec.bed.drawers} onChange={(v) => setBed({ drawers: v })} />
            )}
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
