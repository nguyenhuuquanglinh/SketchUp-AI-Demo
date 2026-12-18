import { useState } from 'react'
import { api, type Paper } from '../api/client'
import { saveBlob } from '../download'
import { HardwareList } from './HardwareList'
import type { CutList, FurnitureSpec, HardwareItem } from '../types'

interface Props {
  cutList: CutList
  hardware?: HardwareItem[]
  spec: FurnitureSpec
  /** Thiết kế đã lưu: server giữ nguyên vật liệu và thông số xưởng đã lưu. */
  designId?: number
}

/** Số hiển thị: dấu thập phân ",", bỏ ".0" thừa. */
const fmt = (n: number, digits = 1) =>
  new Intl.NumberFormat('vi-VN', { maximumFractionDigits: digits, useGrouping: false }).format(n)

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <>
      <h3>{title}</h3>
      {children}
    </>
  )
}

export function CutListPanel({ cutList, hardware = [], spec, designId }: Props) {
  const [busy, setBusy] = useState(false)
  const [errors, setErrors] = useState<string[]>([])
  const [paper, setPaper] = useState<Paper>('a3')

  async function download(format: 'csv' | 'xlsx' | 'pdf') {
    setBusy(true)
    setErrors([])
    const r =
      format === 'pdf'
        ? await api.exportDrawing(spec, paper, designId)
        : await api.exportCutList(spec, format, designId)
    setBusy(false)
    if (!r.ok) {
      setErrors(r.errors)
      return
    }
    saveBlob(r.data.blob, r.data.filename)
  }

  const totalEdge = cutList.summary.reduce((s, x) => s + x.edge_banding_m, 0)

  return (
    <div className="cut-list">
      <div className="row">
        <button disabled={busy} onClick={() => download('csv')}>
          Tải CSV
        </button>
        <button disabled={busy} onClick={() => download('xlsx')}>
          Tải Excel
        </button>
        <select
          aria-label="Khổ giấy bản vẽ"
          className="paper-select"
          value={paper}
          disabled={busy}
          onChange={(e) => setPaper(e.target.value as Paper)}
        >
          <option value="a3">A3 ngang</option>
          <option value="a4">A4 ngang</option>
        </select>
        <button disabled={busy} onClick={() => download('pdf')}>
          Tải bản vẽ PDF
        </button>
      </div>
      {errors.length > 0 && (
        <ul className="errors">
          {errors.map((e) => (
            <li key={e}>{e}</li>
          ))}
        </ul>
      )}

      {cutList.rows.length === 0 ? (
        <p className="muted">Không có tấm nào cần cắt.</p>
      ) : (
        <table>
          <thead>
            <tr>
              <th>Tên</th>
              <th>Vật liệu</th>
              <th className="num">Dày</th>
              <th className="num">Dài</th>
              <th className="num">Rộng</th>
              <th className="num">SL</th>
              <th>Dán cạnh</th>
            </tr>
          </thead>
          <tbody>
            {cutList.rows.map((r, i) => (
              <tr key={i} className={r.oversize ? 'oversize' : undefined}>
                <td>
                  {r.name}
                  {r.oversize && r.warning && <span className="row-warning">{r.warning}</span>}
                </td>
                <td>{r.material}</td>
                <td className="num">{fmt(r.thickness)}</td>
                <td className="num">{fmt(r.length)}</td>
                <td className="num">{fmt(r.width)}</td>
                <td className="num">{r.quantity}</td>
                <td>{r.edges}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}

      <Section title="Tổng hợp">
        <table>
          <thead>
            <tr>
              <th>Vật liệu</th>
              <th className="num">Dày</th>
              <th className="num">Diện tích (m²)</th>
            </tr>
          </thead>
          <tbody>
            {cutList.summary.map((s, i) => (
              <tr key={i}>
                <td>{s.material}</td>
                <td className="num">{fmt(s.thickness)}</td>
                <td className="num">{fmt(s.area_m2, 2)}</td>
              </tr>
            ))}
          </tbody>
        </table>
        <p>Tổng chỉ dán cạnh: {fmt(totalEdge, 2)} m</p>
      </Section>

      {cutList.countertop.length > 0 && (
        <Section title="Mặt bàn">
          <table>
            <thead>
              <tr>
                <th>Tên</th>
                <th className="num">Dài</th>
                <th className="num">Sâu</th>
                <th className="num">Dày</th>
                <th className="num">SL</th>
              </tr>
            </thead>
            <tbody>
              {cutList.countertop.map((c, i) => (
                <tr key={i}>
                  <td>{c.name}</td>
                  <td className="num">{fmt(c.length)}</td>
                  <td className="num">{fmt(c.depth)}</td>
                  <td className="num">{fmt(c.thickness)}</td>
                  <td className="num">{c.quantity}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </Section>
      )}

      {cutList.solid_wood.length > 0 && (
        <Section title="Gỗ thanh">
          <table>
            <thead>
              <tr>
                <th>Tên</th>
                <th className="num">Dài</th>
                <th>Tiết diện</th>
                <th className="num">SL</th>
              </tr>
            </thead>
            <tbody>
              {cutList.solid_wood.map((w, i) => (
                <tr key={i}>
                  <td>{w.name}</td>
                  <td className="num">{fmt(w.length)}</td>
                  <td>{w.section}</td>
                  <td className="num">{w.quantity}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </Section>
      )}

      <HardwareList items={hardware} />
    </div>
  )
}
