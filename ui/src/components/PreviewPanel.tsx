import { useState } from 'react'
import type { PanelInfo, PreviewResult } from '../types'
import { CutListPanel } from './CutListPanel'

interface Props {
  result: PreviewResult | null
  designId?: number
}

/**
 * Hình chiếu đứng để kiểm tra nhanh bố cục:
 * - tủ: nhìn từ phía trước (mặt phẳng XZ)
 * - giường: nhìn từ bên hông (mặt phẳng YZ), vì nhìn trước chỉ thấy cuối giường
 */
function ElevationView({ panels, side }: { panels: PanelInfo[]; side: boolean }) {
  const h0 = (p: PanelInfo) => (side ? p.y : p.x)
  const hs = (p: PanelInfo) => (side ? p.size_y : p.size_x)
  const depth = (p: PanelInfo) => (side ? p.x : p.y)
  const minH = Math.min(...panels.map(h0))
  const maxH = Math.max(...panels.map((p) => h0(p) + hs(p)))
  const maxZ = Math.max(...panels.map((p) => p.z + p.size_z))
  const pad = 40
  // vẽ khối ở xa trước, khối gần người nhìn sau cùng
  const ordered = [...panels].sort((a, b) => depth(b) - depth(a))

  return (
    <svg
      className="front-view"
      viewBox={`${minH - pad} ${-pad} ${maxH - minH + 2 * pad} ${maxZ + 2 * pad}`}
      preserveAspectRatio="xMidYMid meet"
    >
      <g transform={`scale(1,-1) translate(0, ${-maxZ})`}>
        {ordered.map((p, i) => (
          <rect
            key={i}
            x={h0(p)}
            y={p.z}
            width={hs(p)}
            height={p.size_z}
            className={`role-${p.role}`}
            vectorEffect="non-scaling-stroke"
          >
            <title>{`${p.name}: ${Math.round(p.size_x)} × ${Math.round(p.size_y)} × ${Math.round(p.size_z)} mm`}</title>
          </rect>
        ))}
      </g>
    </svg>
  )
}

export function PreviewPanel({ result, designId }: Props) {
  const [tab, setTab] = useState<'view' | 'cut'>('view')
  if (!result) return null

  if (!result.ok) {
    return (
      <section className="card errors">
        <h2>Spec chưa hợp lệ</h2>
        <ul>
          {(result.errors ?? []).map((e) => (
            <li key={e}>{e}</li>
          ))}
        </ul>
      </section>
    )
  }

  const panels = result.panels ?? []
  const isBed = result.spec?.type === 'bed'
  const b = result.bounds_mm
  const size = b ? b.max.map((v, i) => Math.round(v - b.min[i])) : null

  return (
    <section className="card">
      <h2>Xem trước</h2>
      {result.notes && result.notes.length > 0 && (
        <ul className="notes">
          {result.notes.map((n, i) => (
            <li key={`${i}-${n}`}>{n}</li>
          ))}
        </ul>
      )}
      <div className="tabs">
        <button className={tab === 'view' ? 'active' : ''} onClick={() => setTab('view')}>
          Hình chiếu &amp; chi tiết
        </button>
        <button className={tab === 'cut' ? 'active' : ''} onClick={() => setTab('cut')}>
          Bảng cắt
        </button>
      </div>
      {tab === 'cut' ? (
        result.cut_list && result.spec ? (
          <CutListPanel cutList={result.cut_list} spec={result.spec} designId={designId} />
        ) : (
          <p className="muted">Chưa có bảng cắt.</p>
        )
      ) : (
        <>
          {size && (
            <p className="muted">
              Kích thước bao: {size[0]} × {size[1]} × {size[2]} mm (rộng × sâu × cao) · {panels.length} chi
              tiết
            </p>
          )}
          {panels.length > 0 && (
            <>
              <p className="muted">{isBed ? 'Nhìn từ bên hông' : 'Nhìn từ phía trước'}</p>
              <ElevationView panels={panels} side={isBed} />
            </>
          )}
          <details>
            <summary>Danh sách chi tiết (dài × rộng × dày)</summary>
            <table>
              <thead>
                <tr>
                  <th>Tên</th>
                  <th>Kích thước (mm)</th>
                </tr>
              </thead>
              <tbody>
                {panels.map((p, i) => {
                  const cut = [p.size_x, p.size_y, p.size_z].sort((a, b) => b - a).map(Math.round)
                  return (
                    <tr key={i}>
                      <td>{p.name}</td>
                      <td>{cut.join(' × ')}</td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </details>
        </>
      )}
    </section>
  )
}
