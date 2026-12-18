export type { FurnitureSpec } from './furniture-spec'
import type { FurnitureSpec } from './furniture-spec'

export type FurnitureType = FurnitureSpec['type']

/** Loại giường (nhìn từ bên hông). Theo loại, không theo việc spec có khối `bed`. */
export const isBedType = (type: FurnitureType | undefined) => type === 'bed' || type === 'bed_drawers'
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
  errors?: string[]
  spec?: FurnitureSpec
  panels?: PanelInfo[]
  bounds_mm?: Bounds | null
  cut_list?: CutList
  hardware?: HardwareItem[]
  notes?: string[]
}

/** Một dòng phụ kiện (bản lề, ray, tay nắm) — không nằm trong bảng cắt ván. */
export interface HardwareItem {
  name: string
  unit: string
  quantity: number
  detail: string
}

/** Một dòng bảng cắt (đã gộp tấm giống nhau). Đơn vị mm. */
export interface CutListRow {
  name: string
  role: string
  material: string
  thickness: number
  length: number
  width: number
  quantity: number
  edges: '4 cạnh' | '1 dài' | '1 ngắn' | ''
  edge_length_mm: number
  oversize: boolean
  warning: string | null
}

export interface CutListSummary {
  material: string
  thickness: number
  area_m2: number
  edge_banding_m: number
}

export interface CountertopItem {
  name: string
  length: number
  depth: number
  thickness: number
  quantity: number
}

export interface SolidWoodItem {
  name: string
  length: number
  section: string
  quantity: number
}

export interface CutList {
  rows: CutListRow[]
  summary: CutListSummary[]
  countertop: CountertopItem[]
  solid_wood: SolidWoodItem[]
  warnings: string[]
}

export interface BuildResult {
  ok: true
  panel_count: number
  persistent_id: number
  bounds_mm: Bounds | null
}

/** Một loại nội thất trong danh mục (GET /api/v1/catalog). */
export interface CatalogEntry {
  type: FurnitureType
  label: string
  default_spec: FurnitureSpec
}

/** Một món nội thất đã dựng trong model SketchUp đang mở. */
export interface BuiltItem {
  persistent_id: number
  name: string
  type: FurnitureType
  size_mm: [number, number, number]
}

export interface WorkshopMaterial {
  name: string
  color: string
  thickness: number
  sheet_length: number
  sheet_width: number
  is_default: boolean
  note: string | null
}

/** Xưởng (GET /api/v1/workshops). Đơn vị mm. */
export interface Workshop {
  id: number
  name: string
  is_active: boolean
  design_count: number
  materials: WorkshopMaterial[]
  back_thickness: number
  door_gap: number
  drawer_slide_gap: number
  drawer_slide_length: number
  edge_banding: string
}

/** Dữ liệu gửi khi tạo / sửa xưởng. */
export type WorkshopInput = Omit<Workshop, 'id' | 'is_active' | 'design_count'>

export interface DesignSummary {
  id: number
  name: string
  workshop_id: number | null
  workshop: { id: number; name: string } | null
  furniture_type: FurnitureType
  is_template: boolean
  spec: FurnitureSpec
  created_at: string
  updated_at: string
}

export interface Revision {
  id: number
  spec: FurnitureSpec
  source: 'ai' | 'manual'
  prompt: string | null
  model: string | null
  input_tokens: number | null
  output_tokens: number | null
  created_at: string
}

export interface Design extends DesignSummary {
  revisions: Revision[]
}

export interface DesignResult {
  ok: true
  spec: FurnitureSpec
  usage: { model?: string; input_tokens?: number; output_tokens?: number }
  design: Design
}

/** POST /sketchup/review: AI xem ảnh chụp khung nhìn, đề xuất spec (đã kiểm bằng lõi). */
export interface ViewReviewResult {
  ok: true
  explanation: string
  /** Spec đề xuất. */
  spec: FurnitureSpec
  /** Spec hiện tại sau khi server áp xưởng: so sánh với `spec` cùng dạng. */
  current: FurnitureSpec
  /** Ảnh PNG đã gửi AI (base64). */
  image_base64: string
  usage: { model?: string; input_tokens?: number; output_tokens?: number }
}

export interface HealthResult {
  ok: true
  sketchup: { connected: boolean; version?: string; sketchup_version?: string; message?: string }
  db: { connected: boolean }
}

/** Kích thước chỗ đặt (mm); chỉ chiều dài tường là bắt buộc. */
export interface Room {
  wall_length: number
  ceiling_height?: number
  max_depth?: number
}

/** Một phương án AI gợi ý (POST /api/v1/design/options); chưa lưu. */
export interface DesignOption {
  title: string
  reason: string
  spec: FurnitureSpec
  panels: PanelInfo[]
  bounds_mm: Bounds | null
}

export interface DesignOptionsResult {
  ok: true
  options: DesignOption[]
  note: string
}
