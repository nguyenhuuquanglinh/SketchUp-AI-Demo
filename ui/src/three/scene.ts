import type { PanelInfo } from '../types'

/**
 * Logic thuần cho khung xem 3D (không import three để test nhanh và để chunk chính không kéo three).
 *
 * Hệ trục lõi (mm): X rộng trái → phải, Y sâu trước (y = 0) → sau, Z cao sàn → lên.
 * Hệ trục three.js (mét): Y lên, người xem đứng phía +Z.
 * Đổi trục: (x, y, z)ₗõᵢ → (x, z, −y)₃D / 1000 — phép quay, không lật gương.
 */
export type Vec3 = [number, number, number]

/** Khối bao theo trục lõi, mm. */
export interface Bounds {
  min: Vec3
  max: Vec3
}

/** Một khối hộp trong cảnh 3D: tâm + kích thước, mét. */
export interface Box3D {
  center: Vec3
  size: Vec3
}

const MM = 1000

export function sceneBounds(panels: PanelInfo[]): Bounds | null {
  if (panels.length === 0) return null
  const min: Vec3 = [Infinity, Infinity, Infinity]
  const max: Vec3 = [-Infinity, -Infinity, -Infinity]
  for (const p of panels) {
    const lo = [p.x, p.y, p.z]
    const hi = [p.x + p.size_x, p.y + p.size_y, p.z + p.size_z]
    for (let i = 0; i < 3; i++) {
      min[i] = Math.min(min[i], lo[i])
      max[i] = Math.max(max[i], hi[i])
    }
  }
  return { min, max }
}

/** Đặt món đồ giữa gốc theo phương ngang (X, Y lõi), đáy khối bao trên sàn. */
export function panelToBox(p: PanelInfo, b: Bounds): Box3D {
  const cx = (b.min[0] + b.max[0]) / 2
  const cy = (b.min[1] + b.max[1]) / 2
  const floor = b.min[2]
  return {
    center: [
      (p.x + p.size_x / 2 - cx) / MM,
      (p.z + p.size_z / 2 - floor) / MM,
      -(p.y + p.size_y / 2 - cy) / MM,
    ],
    size: [p.size_x / MM, p.size_z / MM, p.size_y / MM],
  }
}

/** Màu một khối theo vai trò — cùng bảng màu với hình chiếu 2D (`.front-view .role-*` trong styles.css). */
export interface RoleStyle {
  color: string
  opacity: number
}

const DEFAULT_STYLE: RoleStyle = { color: '#e9dfcf', opacity: 1 }
const FRONT_STYLE: RoleStyle = { color: '#c8dceb', opacity: 0.75 }

const ROLE_STYLES: Record<string, RoleStyle> = {
  back: { color: '#d6ccbb', opacity: 1 },
  door: FRONT_STYLE,
  drawer_front: FRONT_STYLE,
  countertop: { color: '#4a4a4a', opacity: 1 },
  mattress: { color: '#ffffff', opacity: 0.85 },
}

export function roleStyle(role: string): RoleStyle {
  return ROLE_STYLES[role] ?? DEFAULT_STYLE
}
