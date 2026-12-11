import type { PanelInfo } from '../types'

/**
 * Hình chiếu đứng để kiểm tra nhanh bố cục:
 * - tủ: nhìn từ phía trước (mặt phẳng XZ)
 * - giường: nhìn từ bên hông (mặt phẳng YZ), vì nhìn trước chỉ thấy cuối giường
 */
export function ElevationView({ panels, side }: { panels: PanelInfo[]; side: boolean }) {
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
