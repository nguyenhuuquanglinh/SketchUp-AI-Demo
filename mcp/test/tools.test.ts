import { describe, expect, it } from 'vitest'
import { callTool, findTool, TOOLS } from '../src/tools.ts'
import { FakeApi, unavailable } from './fake-api.ts'

const WARDROBE = { type: 'wardrobe', width: 1600, height: 2200, depth: 600 }

function text(result: { content: Array<{ type: string; text?: string }> }): string {
  return result.content.map((c) => c.text ?? '').join('\n')
}

describe('bộ tool', () => {
  it('tên tool không trùng, mọi tool có mô tả và openWorldHint false', () => {
    const names = TOOLS.map((t) => t.name)
    expect(new Set(names).size).toBe(names.length)
    for (const tool of TOOLS) {
      expect(tool.description.length).toBeGreaterThan(20)
      expect(tool.annotations.openWorldHint).toBe(false)
      expect(tool.annotations.title).toBe(tool.title)
    }
  })

  it('tool lạ → lỗi', async () => {
    expect(() => findTool('eval_ruby')).toThrow(/Không có tool/)
  })

  it('khoá lạ trong tham số bị từ chối, không gọi API', async () => {
    const api = new FakeApi()
    const result = await callTool('list_sketchup_furniture', { path: '/etc/passwd' }, api)
    expect(result.isError).toBe(true)
    expect(api.calls).toEqual([])
  })

  it('lỗi kết nối API → isError với hướng dẫn, không ném', async () => {
    const result = await callTool('list_sketchup_furniture', {}, new FakeApi(unavailable()))
    expect(result.isError).toBe(true)
    expect(text(result)).toMatch(/Không kết nối được API AI Furniture/)
  })

  it('API trả lỗi → isError kèm mã HTTP và danh sách lỗi', async () => {
    const api = new FakeApi({ status: 503, json: { ok: false, errors: ['SketchUp chưa mở hoặc cầu nối chưa bật'] } })
    const result = await callTool('list_sketchup_furniture', {}, api)
    expect(result.isError).toBe(true)
    expect(text(result)).toBe('Lỗi 503: SketchUp chưa mở hoặc cầu nối chưa bật')
  })

  it('lỗi dạng {trường: thông báo} được nối lại', async () => {
    const api = new FakeApi({ status: 422, json: { ok: false, errors: { width: 'quá lớn', depth: 'quá nhỏ' } } })
    const result = await callTool('build_in_sketchup', { spec: WARDROBE }, api)
    expect(text(result)).toBe('Lỗi 422: width: quá lớn; depth: quá nhỏ')
  })

  it('phản hồi không phải JSON → isError', async () => {
    const result = await callTool('list_sketchup_furniture', {}, new FakeApi({ status: 502, body: Buffer.from('<html>') }))
    expect(result.isError).toBe(true)
    expect(text(result)).toMatch(/Lỗi 502/)
  })
})

describe('list_sketchup_furniture', () => {
  it('GET /api/v1/sketchup/furniture, trả danh sách món (bỏ "ok")', async () => {
    const items = [{ persistent_id: 12, name: 'AI: Tủ áo' }]
    const api = new FakeApi({ json: { ok: true, items } })
    const result = await callTool('list_sketchup_furniture', {}, api)
    expect(api.calls).toEqual([{ method: 'GET', path: '/api/v1/sketchup/furniture', options: {} }])
    expect(result.isError).toBeFalsy()
    expect(JSON.parse(text(result))).toEqual({ items })
  })

  it('chỉ đọc', () => {
    expect(findTool('list_sketchup_furniture').annotations).toMatchObject({ readOnlyHint: true, destructiveHint: false })
  })
})

describe('build_in_sketchup', () => {
  it('POST /api/v1/sketchup/build với spec (+ design_id), chờ 60 s', async () => {
    const api = new FakeApi({ json: { ok: true, persistent_id: 7, panels: 14 } })
    const result = await callTool('build_in_sketchup', { spec: WARDROBE, design_id: 3 }, api)
    expect(api.calls).toEqual([
      { method: 'POST', path: '/api/v1/sketchup/build', options: { body: { spec: WARDROBE, design_id: 3 }, timeoutMs: 60_000 } },
    ])
    expect(JSON.parse(text(result))).toEqual({ persistent_id: 7, panels: 14 })
  })

  it('không gửi design_id khi không có', async () => {
    const api = new FakeApi()
    await callTool('build_in_sketchup', { spec: WARDROBE }, api)
    expect(api.calls[0]!.options.body).toEqual({ spec: WARDROBE })
  })

  it.each([
    [{}],
    [{ spec: 'tủ áo' }],
    [{ spec: [1, 2] }],
    [{ spec: WARDROBE, design_id: 0 }],
    [{ spec: WARDROBE, design_id: '3' }],
    [{ spec: { notes: 'x'.repeat(70 * 1024) } }],
  ])('tham số sai %j bị từ chối, không gọi API', async (args) => {
    const api = new FakeApi()
    const result = await callTool('build_in_sketchup', args, api)
    expect(result.isError).toBe(true)
    expect(api.calls).toEqual([])
  })

  it('ghi, không phá huỷ, không idempotent', () => {
    expect(findTool('build_in_sketchup').annotations).toMatchObject({
      readOnlyHint: false,
      destructiveHint: false,
      idempotentHint: false,
    })
  })
})

describe('delete_sketchup_furniture', () => {
  it('DELETE /api/v1/sketchup/furniture/<persistent_id>', async () => {
    const api = new FakeApi({ json: { ok: true, deleted: 42 } })
    const result = await callTool('delete_sketchup_furniture', { persistent_id: 42 }, api)
    expect(api.calls).toEqual([{ method: 'DELETE', path: '/api/v1/sketchup/furniture/42', options: {} }])
    expect(JSON.parse(text(result))).toEqual({ deleted: 42 })
  })

  it.each([[{}], [{ persistent_id: 0 }], [{ persistent_id: -1 }], [{ persistent_id: 1.5 }], [{ persistent_id: '42' }],
    [{ persistent_id: '42/../../x' }], [{ persistent_id: 2 ** 60 }], [{ persistent_id: [1, 2] }]])(
    'id sai %j bị từ chối, không gọi API',
    async (args) => {
      const api = new FakeApi()
      const result = await callTool('delete_sketchup_furniture', args, api)
      expect(result.isError).toBe(true)
      expect(api.calls).toEqual([])
    },
  )

  it('id không có → lỗi 404 của API', async () => {
    const api = new FakeApi({ status: 404, json: { ok: false, errors: ['Không có món nội thất #9'] } })
    expect(text(await callTool('delete_sketchup_furniture', { persistent_id: 9 }, api))).toBe(
      'Lỗi 404: Không có món nội thất #9',
    )
  })

  it('phá huỷ, idempotent', () => {
    expect(findTool('delete_sketchup_furniture').annotations).toMatchObject({
      readOnlyHint: false,
      destructiveHint: true,
      idempotentHint: true,
    })
  })
})
