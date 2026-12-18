import { lazy, Suspense, useState } from 'react'
import type { PreviewResult } from '../types'
import { isBedType } from '../types'
import { CutListPanel } from './CutListPanel'
import { ElevationView } from './ElevationView'
import { ExportButtons } from './ExportButtons'
import { View3DBoundary } from './View3DBoundary'

// three.js nặng: chỉ tải khi mở tab 3D lần đầu (chunk riêng).
const Preview3D = lazy(() => import('./Preview3D'))

interface Props {
  result: PreviewResult | null
  designId?: number
  /** SketchUp đã kết nối: bật các nút xuất file. */
  connected?: boolean
  /** Tên thiết kế, dùng đặt tên file xuất. */
  name?: string
}

export function PreviewPanel({ result, designId, connected = false, name }: Props) {
  const [tab, setTab] = useState<'view' | '3d' | 'cut'>('view')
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
  const isBed = isBedType(result.spec?.type)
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
      <ExportButtons connected={connected} name={name} designId={designId} />
      <div className="tabs">
        <button className={tab === 'view' ? 'active' : ''} onClick={() => setTab('view')}>
          Hình chiếu &amp; chi tiết
        </button>
        <button className={tab === '3d' ? 'active' : ''} onClick={() => setTab('3d')}>
          3D
        </button>
        <button className={tab === 'cut' ? 'active' : ''} onClick={() => setTab('cut')}>
          Bảng cắt
        </button>
      </div>
      {tab === '3d' ? (
        panels.length > 0 ? (
          <View3DBoundary>
            <Suspense fallback={<p className="muted">Đang tải 3D…</p>}>
              <Preview3D panels={panels} />
            </Suspense>
          </View3DBoundary>
        ) : (
          <p className="muted">Chưa có chi tiết để xem 3D.</p>
        )
      ) : tab === 'cut' ? (
        result.cut_list && result.spec ? (
          <CutListPanel
            cutList={result.cut_list}
            hardware={result.hardware ?? []}
            spec={result.spec}
            designId={designId}
          />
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
