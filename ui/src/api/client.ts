import type {
  BuildResult,
  BuiltItem,
  CatalogEntry,
  Design,
  DesignOptionsResult,
  DesignResult,
  DesignSummary,
  FurnitureSpec,
  HealthResult,
  PreviewResult,
  Room,
  ViewReviewResult,
  Workshop,
  WorkshopInput,
} from '../types'

/**
 * Kết quả mọi lời gọi API: không bao giờ throw, lỗi mạng cũng trả về { ok: false }.
 * Lỗi kiểm tra theo trường (vd xưởng: {"materials[0].thickness": "..."}) nằm ở `fieldErrors`;
 * `errors` luôn là danh sách thông báo để hiện chung.
 */
export type ApiResult<T> =
  | { ok: true; data: T }
  | { ok: false; status: number; errors: string[]; fieldErrors?: Record<string, string> }

const BASE = '/api/v1'

async function request<T>(method: string, path: string, body?: unknown): Promise<ApiResult<T>> {
  let res: Response
  try {
    res = await fetch(`${BASE}${path}`, {
      method,
      headers: body === undefined ? undefined : { 'Content-Type': 'application/json' },
      body: body === undefined ? undefined : JSON.stringify(body),
    })
  } catch {
    return {
      ok: false,
      status: 0,
      errors: ['Không kết nối được backend. Docker đã chạy chưa (make up)?'],
    }
  }

  if (res.status === 204) return { ok: true, data: undefined as T }

  let payload: unknown = null
  try {
    payload = await res.json()
  } catch {
    // body không phải JSON (vd proxy lỗi 502 trả HTML)
  }

  if (res.ok) return { ok: true, data: payload as T }

  return errorResult(res.status, (payload as { errors?: unknown } | null)?.errors)
}

type ApiError = Extract<ApiResult<never>, { ok: false }>

function errorResult(status: number, errors: unknown): ApiError {
  if (errors && typeof errors === 'object' && !Array.isArray(errors)) {
    const fieldErrors = Object.fromEntries(Object.entries(errors as Record<string, unknown>).map(([k, v]) => [k, String(v)]))
    const messages = Object.values(fieldErrors)
    return { ok: false, status, errors: messages.length > 0 ? messages : [`Backend trả về lỗi ${status}`], fieldErrors }
  }
  return {
    ok: false,
    status,
    errors: Array.isArray(errors) && errors.length > 0 ? errors.map(String) : [`Backend trả về lỗi ${status}`],
  }
}

/** Tên file từ header Content-Disposition (filename*=UTF-8''...), không có thì dùng tên mặc định. */
function filenameFrom(res: Response, fallback: string): string {
  const header = res.headers.get('Content-Disposition') ?? ''
  const encoded = /filename\*=UTF-8''([^;]+)/i.exec(header)?.[1]
  if (encoded) {
    try {
      return decodeURIComponent(encoded)
    } catch {
      // bỏ qua, dùng tên mặc định
    }
  }
  return /filename="([^"]+)"/i.exec(header)?.[1] ?? fallback
}

/** POST JSON rồi nhận file (blob + tên từ Content-Disposition); lỗi trả về như `request`. */
async function downloadFile(
  path: string,
  body: unknown,
  fallbackName: string,
): Promise<ApiResult<{ blob: Blob; filename: string }>> {
  let res: Response
  try {
    res = await fetch(`${BASE}${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    })
  } catch {
    return {
      ok: false,
      status: 0,
      errors: ['Không kết nối được backend. Docker đã chạy chưa (make up)?'],
    }
  }
  if (res.ok) {
    return {
      ok: true,
      data: {
        blob: await res.blob(),
        filename: filenameFrom(res, fallbackName),
      },
    }
  }
  let payload: unknown = null
  try {
    payload = await res.json()
  } catch {
    // body không phải JSON
  }
  return errorResult(res.status, (payload as { errors?: unknown } | null)?.errors)
}

const downloadCutList = (spec: FurnitureSpec, format: 'csv' | 'xlsx', designId?: number) =>
  downloadFile(
    `/cut-list/export?format=${format}`,
    { spec, ...(designId === undefined ? {} : { design_id: designId }) },
    `bang-cat.${format}`,
  )

export type Paper = 'a3' | 'a4'

/** Bản vẽ 2D PDF (hình chiếu + kích thước + bảng vật tư); thiết kế đã lưu thì server giữ thông số đã lưu. */
const downloadDrawing = (spec: FurnitureSpec, paper: Paper, designId?: number) =>
  downloadFile(
    `/drawing.pdf?paper=${paper}`,
    { spec, ...(designId === undefined ? {} : { design_id: designId }) },
    'ban-ve.pdf',
  )

export type ExportFormat = 'skp' | 'dae' | 'png'

/** Xuất toàn bộ model đang mở trong SketchUp qua cầu nối; tên file theo thiết kế đã lưu hoặc `name`. */
const exportModel = (format: ExportFormat, name?: string, designId?: number) =>
  downloadFile(
    '/sketchup/export',
    { format, ...(name ? { name } : {}), ...(designId === undefined ? {} : { design_id: designId }) },
    `thiet-ke.${format}`,
  )

const unwrap = <T, K extends keyof T>(r: ApiResult<T>, key: K): ApiResult<T[K]> =>
  r.ok ? { ok: true, data: r.data[key] } : r

export interface DesignPatch {
  name?: string
  spec?: FurnitureSpec
  is_template?: boolean
}

export const api = {
  health: () => request<HealthResult>('GET', '/health'),

  catalog: async () => unwrap(await request<{ types: CatalogEntry[] }>('GET', '/catalog'), 'types'),

  preview: (spec: FurnitureSpec, designId?: number) =>
    request<PreviewResult>('POST', '/preview', { spec, ...(designId === undefined ? {} : { design_id: designId }) }),

  listWorkshops: async () => unwrap(await request<{ workshops: Workshop[] }>('GET', '/workshops'), 'workshops'),

  activeWorkshop: async () => unwrap(await request<{ workshop: Workshop }>('GET', '/workshops/active'), 'workshop'),

  activateWorkshop: async (id: number) =>
    unwrap(await request<{ workshop: Workshop }>('POST', `/workshops/${id}/activate`), 'workshop'),

  createWorkshop: async (attrs: WorkshopInput) =>
    unwrap(await request<{ workshop: Workshop }>('POST', '/workshops', attrs), 'workshop'),

  updateWorkshop: async (id: number, attrs: WorkshopInput) =>
    unwrap(await request<{ workshop: Workshop }>('PATCH', `/workshops/${id}`, attrs), 'workshop'),

  deleteWorkshop: (id: number, moveTo?: number) =>
    request<undefined>('DELETE', moveTo === undefined ? `/workshops/${id}` : `/workshops/${id}?move_to=${moveTo}`),

  exportCutList: downloadCutList,

  exportDrawing: downloadDrawing,

  exportModel,

  design: (prompt: string, currentSpec: FurnitureSpec | null, designId?: number) =>
    request<DesignResult>('POST', '/design', {
      prompt,
      current_spec: currentSpec,
      ...(designId === undefined ? {} : { design_id: designId }),
    }),

  designOptions: (prompt: string, room: Room) =>
    request<DesignOptionsResult>('POST', '/design/options', { prompt, room }),

  sketchupStatus: () =>
    request<{ connected: true; version: string; sketchup_version: string }>('GET', '/sketchup/status'),

  /** Chụp khung nhìn SketchUp, gửi ảnh + spec + ghi chú cho AI; không lưu, không dựng. */
  reviewView: (spec: FurnitureSpec, note: string, designId?: number) =>
    request<ViewReviewResult>('POST', '/sketchup/review', {
      spec,
      ...(note.trim() ? { note: note.trim() } : {}),
      ...(designId === undefined ? {} : { design_id: designId }),
    }),

  build: (spec: FurnitureSpec, designId?: number) =>
    request<BuildResult>('POST', '/sketchup/build', { spec, ...(designId === undefined ? {} : { design_id: designId }) }),

  listBuilt: async () => unwrap(await request<{ items: BuiltItem[] }>('GET', '/sketchup/furniture'), 'items'),

  deleteBuilt: (id: number) => request<unknown>('DELETE', `/sketchup/furniture/${id}`),

  listDesigns: async (template?: boolean, workshopId?: number) => {
    const query = new URLSearchParams()
    if (template !== undefined) query.set('template', String(template))
    if (workshopId !== undefined) query.set('workshop_id', String(workshopId))
    const qs = query.toString()
    return unwrap(await request<{ designs: DesignSummary[] }>('GET', qs ? `/designs?${qs}` : '/designs'), 'designs')
  },

  /** Mẫu của một xưởng (không truyền xưởng = xưởng đang dùng), lọc theo loại và tên. */
  listTemplates: async (filter: { workshopId?: number; type?: string; q?: string }) => {
    const query = new URLSearchParams({ template: 'true' })
    if (filter.workshopId !== undefined) query.set('workshop_id', String(filter.workshopId))
    if (filter.type) query.set('type', filter.type)
    if (filter.q?.trim()) query.set('q', filter.q.trim())
    return unwrap(await request<{ designs: DesignSummary[] }>('GET', `/designs?${query.toString()}`), 'designs')
  },

  /** Bản sao thành mẫu, cùng xưởng; thiết kế gốc giữ nguyên. */
  saveAsTemplate: async (id: number, name: string) =>
    unwrap(await request<{ design: Design }>('POST', `/designs/${id}/template`, { name }), 'design'),

  /** Thiết kế mới từ mẫu; `specOverrides` trộn vào spec mẫu (vật liệu vẫn theo mẫu). */
  useTemplate: async (id: number, specOverrides?: FurnitureSpec) =>
    unwrap(
      await request<{ design: Design }>(
        'POST',
        `/designs/${id}/use`,
        specOverrides === undefined ? {} : { spec_overrides: specOverrides },
      ),
      'design',
    ),

  getDesign: async (id: number) =>
    unwrap(await request<{ design: Design }>('GET', `/designs/${id}`), 'design'),

  createDesign: async (name: string, spec: FurnitureSpec, isTemplate = false) =>
    unwrap(
      await request<{ design: Design }>('POST', '/designs', {
        name,
        spec,
        is_template: isTemplate,
      }),
      'design',
    ),

  updateDesign: async (id: number, patch: DesignPatch) =>
    unwrap(await request<{ design: Design }>('PATCH', `/designs/${id}`, patch), 'design'),

  deleteDesign: (id: number) => request<undefined>('DELETE', `/designs/${id}`),
}
