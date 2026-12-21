// Bộ tool của MCP server. Mỗi tool = schema zod chặt (không nhận khoá lạ) + annotations + handler gọi API.
// Không có tool nào chạy code, gọi shell, hay đọc / ghi file theo đường dẫn: chỉ HTTP tới API trên máy này.
import type { CallToolResult, ToolAnnotations } from '@modelcontextprotocol/sdk/types.js'
import { z } from 'zod'
import { ApiUnavailable, type Api, type ApiResponse } from './http.ts'

export const SPEC_MAX_BYTES = 64 * 1024
export const BUILD_TIMEOUT_MS = 70_000 // server chờ cầu nối 60 s; dư 10 s để không báo hết giờ khi SketchUp vẫn dựng xong
export const EXPORT_TIMEOUT_MS = 130_000 // server chờ cầu nối tối đa 120 s
export const CAPTURE_TIMEOUT_MS = 70_000 // server chờ cầu nối tối đa 60 s
const EXPORT_FORMATS = ['skp', 'dae', 'png'] as const
// Cùng quy tắc gốc tên với server / extension (SAFE_STEM).
const EXPORT_FILENAME = /^[a-z0-9]+(?:-[a-z0-9]+)*\.(skp|dae|png)$/
const PNG_SIGNATURE = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])
export const PDF_MAX_BYTES = 16 * 1024 * 1024 // bản vẽ thật ~100 KiB; base64 trong kết quả MCP lớn thêm ~1/3
const PAPERS = ['a3', 'a4'] as const

export interface ToolDef {
  name: string
  title: string
  description: string
  inputSchema: z.ZodObject
  annotations: ToolAnnotations
  handler: (args: any, api: Api) => Promise<CallToolResult>
}

// ---- schema dùng chung -------------------------------------------------------------------------

const id = (what: string) => z.number().int().positive().describe(what)

const spec = z
  .record(z.string(), z.unknown())
  .refine((value) => Buffer.byteLength(JSON.stringify(value), 'utf8') <= SPEC_MAX_BYTES, {
    message: `spec lớn hơn ${SPEC_MAX_BYTES / 1024} KiB`,
  })
  .describe('FurnitureSpec dạng object JSON (xem list_furniture_types để biết type và giá trị mặc định)')

const designId = id('id thiết kế đã lưu: giữ vật liệu / thông số sản xuất đã lưu của thiết kế đó').optional()

// ---- kết quả ------------------------------------------------------------------------------------

export function textResult(data: unknown): CallToolResult {
  return { content: [{ type: 'text', text: JSON.stringify(data, null, 2) }] }
}

export function errorResult(message: string): CallToolResult {
  return { isError: true, content: [{ type: 'text', text: message }] }
}

function describeErrors(errors: unknown): string {
  if (Array.isArray(errors)) return errors.map(String).join('; ')
  if (errors && typeof errors === 'object') {
    return Object.entries(errors).map(([field, message]) => `${field}: ${String(message)}`).join('; ')
  }
  return String(errors ?? '')
}

// Phản hồi lỗi của API ({ok:false, errors}) → thông báo; null nếu thành công.
export function apiError(res: ApiResponse): string | null {
  if (res.status >= 200 && res.status < 300) return null
  const body = res.json() as { errors?: unknown } | undefined
  const detail = body?.errors === undefined ? 'API trả phản hồi không hợp lệ' : describeErrors(body.errors)
  return `Lỗi ${res.status}: ${detail}`
}

// Thân JSON thành công, bỏ khoá "ok"; null nếu không phải object JSON.
function okBody(res: ApiResponse): Record<string, unknown> | null {
  const body = res.json()
  if (!body || typeof body !== 'object' || Array.isArray(body)) return null
  const { ok: _ok, ...rest } = body as Record<string, unknown>
  return rest
}

async function jsonResult(
  res: Promise<ApiResponse>,
  map: (body: Record<string, unknown>) => unknown = (body) => body,
): Promise<CallToolResult> {
  const response = await res
  const failure = apiError(response)
  if (failure) return errorResult(failure)
  const body = okBody(response)
  return body ? textResult(map(body)) : errorResult(`Lỗi ${response.status}: API trả phản hồi không hợp lệ`)
}

const withDesign = (args: { spec: unknown; design_id?: number }) =>
  args.design_id === undefined ? { spec: args.spec } : { spec: args.spec, design_id: args.design_id }

const READ_ONLY: ToolAnnotations = { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false }

function tool(def: Omit<ToolDef, 'annotations'> & { annotations: ToolAnnotations }): ToolDef {
  return { ...def, annotations: { title: def.title, ...def.annotations } }
}

// ---- danh sách tool -----------------------------------------------------------------------------

export const TOOLS: ToolDef[] = [
  tool({
    name: 'list_furniture_types',
    title: 'Loại nội thất',
    description:
      'Liệt kê các loại nội thất hỗ trợ (type, nhãn tiếng Việt, giá trị mặc định, khoảng gợi ý). Gọi đầu tiên để biết cách viết FurnitureSpec.',
    inputSchema: z.strictObject({}),
    annotations: READ_ONLY,
    handler: (_args, api) => jsonResult(api.call('GET', '/api/v1/catalog')),
  }),
  tool({
    name: 'preview_design',
    title: 'Xem trước thiết kế',
    description:
      'Kiểm một FurnitureSpec và xem trước không cần SketchUp: spec đã chuẩn hoá (áp thông số xưởng đang dùng, hoặc của thiết kế design_id), ' +
      'kích thước bao (mm), bảng cắt ván, phụ kiện, số tấm. Spec sai thì trả danh sách lỗi tiếng Việt.',
    inputSchema: z.strictObject({ spec, design_id: designId }),
    annotations: READ_ONLY,
    handler: (args, api) =>
      jsonResult(api.call('POST', '/api/v1/preview', { body: withDesign(args) }), ({ panels, ...rest }) => ({
        ...rest,
        panel_count: Array.isArray(panels) ? panels.length : 0,
      })),
  }),
  tool({
    name: 'list_designs',
    title: 'Thiết kế đã lưu',
    description:
      'Liệt kê thiết kế đã lưu (mới nhất trước). Lọc: template=true chỉ lấy mẫu của xưởng đang dùng, type (vd "wardrobe"), q (tìm theo tên).',
    inputSchema: z.strictObject({
      template: z.boolean().optional().describe('true: chỉ mẫu; false: chỉ thiết kế thường; bỏ trống: tất cả'),
      type: z.string().regex(/^[a-z_]{1,40}$/).optional().describe('Lọc theo type nội thất, vd "wardrobe"'),
      q: z.string().max(100).optional().describe('Tìm theo tên (≤ 100 ký tự)'),
    }),
    annotations: READ_ONLY,
    handler: (args: { template?: boolean; type?: string; q?: string }, api) =>
      jsonResult(
        api.call('GET', '/api/v1/designs', {
          query: { template: args.template === undefined ? undefined : String(args.template), type: args.type, q: args.q },
        }),
      ),
  }),
  tool({
    name: 'get_design',
    title: 'Chi tiết thiết kế',
    description: 'Lấy một thiết kế đã lưu theo id (tên, spec, xưởng, lịch sử sửa). Dùng spec của nó cho preview_design / build_in_sketchup với design_id.',
    inputSchema: z.strictObject({ id: id('id thiết kế, lấy từ list_designs') }),
    annotations: READ_ONLY,
    handler: (args: { id: number }, api) => jsonResult(api.call('GET', `/api/v1/designs/${args.id}`)),
  }),
  tool({
    name: 'sketchup_status',
    title: 'Trạng thái SketchUp',
    description: 'Kiểm SketchUp đã mở và cầu nối AI Furniture đã bật chưa; trả phiên bản và thông tin model đang mở.',
    inputSchema: z.strictObject({}),
    annotations: READ_ONLY,
    handler: (_args, api) => jsonResult(api.call('GET', '/api/v1/sketchup/status')),
  }),
  tool({
    name: 'build_in_sketchup',
    title: 'Dựng trong SketchUp',
    description:
      'Dựng một món nội thất trong model SketchUp đang mở theo spec (thêm vào model, không xoá gì; Undo một lần là mất cả món). ' +
      'Spec đi qua cùng đường kiểm như web: áp thông số xưởng đang dùng (hoặc của thiết kế design_id) rồi kiểm ràng buộc; sai thì báo lỗi, không dựng. ' +
      'Nên gọi preview_design trước để kiểm.',
    inputSchema: z.strictObject({ spec, design_id: designId }),
    annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
    handler: (args, api) =>
      jsonResult(api.call('POST', '/api/v1/sketchup/build', { body: withDesign(args), timeoutMs: BUILD_TIMEOUT_MS })),
  }),
  tool({
    name: 'list_sketchup_furniture',
    title: 'Liệt kê món trong SketchUp',
    description:
      'Liệt kê các món nội thất do AI Furniture dựng trong model SketchUp đang mở, kèm persistent_id (dùng cho delete_sketchup_furniture).',
    inputSchema: z.strictObject({}),
    annotations: READ_ONLY,
    handler: (_args, api) => jsonResult(api.call('GET', '/api/v1/sketchup/furniture')),
  }),
  tool({
    name: 'delete_sketchup_furniture',
    title: 'Xoá một món trong SketchUp',
    description:
      'XOÁ một món nội thất do AI Furniture dựng khỏi model SketchUp đang mở, theo persistent_id lấy từ list_sketchup_furniture. ' +
      'Mỗi lần chỉ xoá một món; Undo trong SketchUp để khôi phục. Hỏi người dùng xác nhận trước khi gọi.',
    inputSchema: z.strictObject({ persistent_id: id('persistent_id của món, lấy từ list_sketchup_furniture') }),
    annotations: { readOnlyHint: false, destructiveHint: true, idempotentHint: true, openWorldHint: false },
    handler: (args: { persistent_id: number }, api) =>
      jsonResult(api.call('DELETE', `/api/v1/sketchup/furniture/${args.persistent_id}`)),
  }),
  tool({
    name: 'export_model',
    title: 'Xuất file từ SketchUp',
    description:
      'Xuất TOÀN BỘ model đang mở trong SketchUp ra .skp (bản sao), .dae (COLLADA) hoặc .png (ảnh 1920 × 1080). ' +
      'Tên file do server đặt theo thiết kế đã lưu (design_id) hoặc name; bản sao nằm trong ~/Documents/AI-Furniture/exports/ trên máy chạy SketchUp. ' +
      'Trả tên file và số byte, không trả nội dung (muốn xem ảnh thì dùng capture_view).',
    inputSchema: z
      .strictObject({
        format: z.enum(EXPORT_FORMATS).describe('skp | dae | png'),
        design_id: id('id thiết kế đã lưu: đặt tên file theo tên thiết kế').optional(),
        name: z.string().max(100).optional().describe('Tên để đặt tên file (server bỏ dấu, ≤ 100 ký tự)'),
      })
      .refine((args) => args.design_id === undefined || args.name === undefined, {
        message: 'Chỉ dùng một trong design_id hoặc name',
      }),
    annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
    handler: async (args: { format: string; design_id?: number; name?: string }, api) => {
      const res = await api.call('POST', '/api/v1/sketchup/export', { body: args, timeoutMs: EXPORT_TIMEOUT_MS })
      const failure = apiError(res)
      if (failure) return errorResult(failure)
      const filename = exportFilename(res, args.format)
      if (!filename) return errorResult('API trả tên file xuất không hợp lệ')
      return textResult({
        format: args.format,
        filename,
        bytes: res.body.length,
        saved_copy: `~/Documents/AI-Furniture/exports/${filename} (trên máy chạy SketchUp)`,
      })
    },
  }),
  tool({
    name: 'capture_view',
    title: 'Chụp khung nhìn SketchUp',
    description:
      'Chụp khung nhìn hiện tại của SketchUp (PNG 1280 × 720, không đổi camera) và trả ảnh để xem / nhận xét. ' +
      'Ảnh chỉ ghi tạm rồi bị xoá. Cần model có ít nhất một món do AI Furniture dựng.',
    inputSchema: z.strictObject({}),
    annotations: READ_ONLY,
    handler: async (_args, api) => {
      const res = await api.call('POST', '/api/v1/sketchup/capture', { body: {}, timeoutMs: CAPTURE_TIMEOUT_MS })
      const failure = apiError(res)
      if (failure) return errorResult(failure)
      const data = (res.json() as { image_base64?: unknown } | undefined)?.image_base64
      const image = typeof data === 'string' ? Buffer.from(data, 'base64') : Buffer.alloc(0)
      if (!image.subarray(0, 8).equals(PNG_SIGNATURE)) return errorResult('API trả ảnh chụp không hợp lệ')
      return {
        content: [
          { type: 'image', data: data as string, mimeType: 'image/png' },
          { type: 'text', text: `Khung nhìn SketchUp hiện tại (PNG 1280 × 720, ${image.length} byte).` },
        ],
      }
    },
  }),
  tool({
    name: 'get_drawing_pdf',
    title: 'Tải bản vẽ PDF',
    description:
      'Bản vẽ 2D PDF (3 hình chiếu có kích thước + khung tên, rồi bảng cắt ván, vật liệu, phụ kiện, ghi chú) — không cần SketchUp. ' +
      'Đầu vào: design_id (thiết kế đã lưu) HOẶC spec (FurnitureSpec, áp thông số xưởng đang dùng); paper a3 (mặc định) hoặc a4. ' +
      'Trả tên file, số byte, số trang và file PDF dạng resource (application/pdf).',
    inputSchema: z
      .strictObject({
        design_id: id('id thiết kế đã lưu, lấy từ list_designs').optional(),
        spec: spec.optional(),
        paper: z.enum(PAPERS).default('a3').describe('Khổ giấy ngang: a3 (mặc định) | a4'),
      })
      .refine((args) => (args.design_id === undefined) !== (args.spec === undefined), {
        message: 'Cần đúng một trong design_id hoặc spec',
      }),
    annotations: READ_ONLY,
    handler: async (args: { design_id?: number; spec?: unknown; paper: string }, api) => {
      const options = { query: { paper: args.paper }, accept: 'application/pdf', maxBytes: PDF_MAX_BYTES }
      const res =
        args.design_id === undefined
          ? await api.call('POST', '/api/v1/drawing.pdf', { body: { spec: args.spec }, ...options })
          : await api.call('GET', `/api/v1/designs/${args.design_id}/drawing.pdf`, options)
      const failure = apiError(res)
      if (failure) return errorResult(failure)
      if (!res.body.subarray(0, 5).equals(Buffer.from('%PDF-'))) return errorResult('API trả file PDF không hợp lệ')
      const source = args.design_id === undefined ? 'spec' : `design-${args.design_id}`
      return {
        content: [
          {
            type: 'text',
            text: JSON.stringify(
              { filename: pdfFilename(res), paper: args.paper, bytes: res.body.length, pages: countPdfPages(res.body) },
              null,
              2,
            ),
          },
          {
            type: 'resource',
            resource: {
              uri: `ai-furniture://drawing/${source}-${args.paper}.pdf`,
              mimeType: 'application/pdf',
              blob: res.body.toString('base64'),
            },
          },
        ],
      }
    },
  }),
]

// Số trang: đếm đối tượng /Type /Page (không tính /Pages). PDF của server (Prawn) không dùng object stream
// nên từ điển trang nằm nguyên văn trong file; API không có header số trang.
export function countPdfPages(pdf: Buffer): number {
  return pdf.toString('latin1').match(/\/Type\s*\/Page(?![A-Za-z])/g)?.length ?? 0
}

// Tên file bản vẽ: filename* (UTF-8, vd "Tủ áo - bản vẽ.pdf") nếu an toàn, không thì tên ASCII dự phòng.
function pdfFilename(res: ApiResponse): string {
  const header = res.header('content-disposition') ?? ''
  const encoded = /filename\*=UTF-8''([^;\s]+)/.exec(header)?.[1]
  if (encoded) {
    try {
      const name = decodeURIComponent(encoded)
      if (/^[^/\\\u0000-\u001f"]{1,200}\.pdf$/.test(name) && !name.startsWith('.')) return name
    } catch {
      // mã hoá hỏng → dùng tên dự phòng
    }
  }
  const fallback = /filename="([a-z0-9-]+\.pdf)"/.exec(header)?.[1]
  return fallback ?? 'ban-ve.pdf'
}

// Tên file trong Content-Disposition của /sketchup/export; sai quy tắc thì null.
function exportFilename(res: ApiResponse, format: string): string | null {
  const match = /^attachment; filename="([^"]*)"$/.exec(res.header('content-disposition') ?? '')
  const name = match?.[1] ?? ''
  const ext = EXPORT_FILENAME.exec(name)?.[1]
  return ext === format ? name : null
}

export function findTool(name: string): ToolDef {
  const found = TOOLS.find((t) => t.name === name)
  if (!found) throw new Error(`Không có tool ${name}`)
  return found
}

// Chạy handler; lỗi kết nối / lỗi bất ngờ thành kết quả isError (MCP server không chết).
export async function runTool(def: ToolDef, args: unknown, api: Api): Promise<CallToolResult> {
  try {
    return await def.handler(args, api)
  } catch (error) {
    if (error instanceof ApiUnavailable) return errorResult(error.message)
    return errorResult(`Lỗi trong MCP server: ${error instanceof Error ? error.message : String(error)}`)
  }
}

// Kiểm tham số bằng schema rồi chạy (dùng trong test; SDK tự kiểm khi chạy thật).
export async function callTool(name: string, args: unknown, api: Api): Promise<CallToolResult> {
  const def = findTool(name)
  const parsed = def.inputSchema.safeParse(args ?? {})
  if (!parsed.success) return errorResult(`Tham số không hợp lệ cho ${name}: ${z.prettifyError(parsed.error)}`)
  return runTool(def, parsed.data, api)
}
