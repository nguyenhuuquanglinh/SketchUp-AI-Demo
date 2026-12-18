// Bộ tool của MCP server. Mỗi tool = schema zod chặt (không nhận khoá lạ) + annotations + handler gọi API.
// Không có tool nào chạy code, gọi shell, hay đọc / ghi file theo đường dẫn: chỉ HTTP tới API trên máy này.
import type { CallToolResult, ToolAnnotations } from '@modelcontextprotocol/sdk/types.js'
import { z } from 'zod'
import { ApiUnavailable, type Api, type ApiResponse } from './http.ts'

export const SPEC_MAX_BYTES = 64 * 1024
export const BUILD_TIMEOUT_MS = 60_000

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
]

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
