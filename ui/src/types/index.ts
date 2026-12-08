export type { FurnitureSpec } from './furniture-spec'
import type { FurnitureSpec } from './furniture-spec'

export type FurnitureType = FurnitureSpec['type']
export type CabinetSpec = NonNullable<FurnitureSpec['cabinet']>
export type SectionSpec = CabinetSpec['sections'][number]
export type BedSpec = NonNullable<FurnitureSpec['bed']>

/** Một tấm ván do Ruby (Core::Panel#to_h) trả về. Đơn vị mm. */
export interface PanelInfo {
  name: string
  role: string
  material: string
  x: number
  y: number
  z: number
  size_x: number
  size_y: number
  size_z: number
}

export interface Bounds {
  min: [number, number, number]
  max: [number, number, number]
}

export interface PreviewResult {
  ok: boolean
  errors: string[]
  spec?: FurnitureSpec
  panels?: PanelInfo[]
  bounds_mm?: Bounds | null
}

export interface BuildResult extends PreviewResult {
  panel_count?: number
}

export interface HostConfig {
  version: string
  sketchup_version: string | null
  backend_url: string
  defaults: Record<FurnitureType, FurnitureSpec>
}

export const TYPE_LABELS: Record<FurnitureType, string> = {
  wardrobe: 'Tủ quần áo',
  kitchen_base: 'Tủ bếp dưới',
  kitchen_wall: 'Tủ bếp trên',
  bookshelf: 'Kệ sách',
  bed: 'Giường',
}
