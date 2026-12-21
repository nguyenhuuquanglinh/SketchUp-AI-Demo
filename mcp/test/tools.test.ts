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
  it('POST /api/v1/sketchup/build với spec (+ design_id), chờ 70 s', async () => {
    const api = new FakeApi({ json: { ok: true, persistent_id: 7, panels: 14 } })
    const result = await callTool('build_in_sketchup', { spec: WARDROBE, design_id: 3 }, api)
    expect(api.calls).toEqual([
      { method: 'POST', path: '/api/v1/sketchup/build', options: { body: { spec: WARDROBE, design_id: 3 }, timeoutMs: 70_000 } },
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

describe('list_furniture_types', () => {
  it('GET /api/v1/catalog', async () => {
    const types = [{ type: 'wardrobe', label: 'Tủ quần áo', defaults: { width: 1600 } }]
    const api = new FakeApi({ json: { types } })
    const result = await callTool('list_furniture_types', {}, api)
    expect(api.calls).toEqual([{ method: 'GET', path: '/api/v1/catalog', options: {} }])
    expect(JSON.parse(text(result))).toEqual({ types })
    expect(findTool('list_furniture_types').annotations.readOnlyHint).toBe(true)
  })
})

describe('preview_design', () => {
  const preview = {
    ok: true,
    spec: WARDROBE,
    panels: [{ name: 'Hông trái' }, { name: 'Hông phải' }, { name: 'Nóc' }],
    bounds_mm: { width: 1600, depth: 600, height: 2200 },
    cut_list: { rows: [] },
    hardware: [{ name: 'Bản lề', qty: 6 }],
    notes: null,
  }

  it('POST /api/v1/preview, bỏ panels thay bằng panel_count', async () => {
    const api = new FakeApi({ json: preview })
    const result = await callTool('preview_design', { spec: WARDROBE, design_id: 5 }, api)
    expect(api.calls).toEqual([
      { method: 'POST', path: '/api/v1/preview', options: { body: { spec: WARDROBE, design_id: 5 } } },
    ])
    const { ok: _ok, panels: _panels, ...rest } = preview
    expect(JSON.parse(text(result))).toEqual({ ...rest, panel_count: 3 })
    expect(findTool('preview_design').annotations.readOnlyHint).toBe(true)
  })

  it('spec sai → isError kèm lỗi kiểm tra', async () => {
    const api = new FakeApi({ status: 422, json: { ok: false, errors: ['Rộng phải từ 300 đến 3000 mm'] } })
    const result = await callTool('preview_design', { spec: { type: 'wardrobe', width: 9000 } }, api)
    expect(result.isError).toBe(true)
    expect(text(result)).toBe('Lỗi 422: Rộng phải từ 300 đến 3000 mm')
  })

  it('thiếu spec bị từ chối', async () => {
    const api = new FakeApi()
    expect((await callTool('preview_design', {}, api)).isError).toBe(true)
    expect(api.calls).toEqual([])
  })
})

describe('list_designs', () => {
  it('GET /api/v1/designs không lọc', async () => {
    const api = new FakeApi({ json: { ok: true, designs: [] } })
    expect(JSON.parse(text(await callTool('list_designs', {}, api)))).toEqual({ designs: [] })
    expect(api.calls).toEqual([
      { method: 'GET', path: '/api/v1/designs', options: { query: { template: undefined, type: undefined, q: undefined } } },
    ])
  })

  it('lọc template / type / q', async () => {
    const api = new FakeApi({ json: { ok: true, designs: [] } })
    await callTool('list_designs', { template: true, type: 'bed_drawers', q: 'phòng ngủ' }, api)
    expect(api.calls[0]!.options.query).toEqual({ template: 'true', type: 'bed_drawers', q: 'phòng ngủ' })
  })

  it.each([[{ type: 'Bed' }], [{ type: 'a/b' }], [{ q: 'x'.repeat(101) }], [{ template: 'yes' }], [{ workshop_id: 1 }]])(
    'tham số sai %j bị từ chối',
    async (args) => {
      const api = new FakeApi()
      expect((await callTool('list_designs', args, api)).isError).toBe(true)
      expect(api.calls).toEqual([])
    },
  )
})

describe('get_design', () => {
  it('GET /api/v1/designs/<id>', async () => {
    const design = { id: 4, name: 'Tủ áo Đông', spec: WARDROBE }
    const api = new FakeApi({ json: { ok: true, design } })
    expect(JSON.parse(text(await callTool('get_design', { id: 4 }, api)))).toEqual({ design })
    expect(api.calls).toEqual([{ method: 'GET', path: '/api/v1/designs/4', options: {} }])
  })

  it('id không có → Lỗi 404', async () => {
    const api = new FakeApi({ status: 404, json: { ok: false, errors: ['Không có thiết kế này'] } })
    expect(text(await callTool('get_design', { id: 99 }, api))).toBe('Lỗi 404: Không có thiết kế này')
  })

  it('id sai bị từ chối', async () => {
    const api = new FakeApi()
    expect((await callTool('get_design', { id: 'abc' }, api)).isError).toBe(true)
    expect(api.calls).toEqual([])
  })
})

describe('sketchup_status', () => {
  it('GET /api/v1/sketchup/status', async () => {
    const api = new FakeApi({ json: { ok: true, connected: true, version: '0.3.0', model: { title: 'x' } } })
    const result = await callTool('sketchup_status', {}, api)
    expect(api.calls).toEqual([{ method: 'GET', path: '/api/v1/sketchup/status', options: {} }])
    expect(JSON.parse(text(result))).toEqual({ connected: true, version: '0.3.0', model: { title: 'x' } })
  })

  it('chưa kết nối → isError với hướng dẫn của API', async () => {
    const api = new FakeApi({ status: 503, json: { ok: false, errors: ['SketchUp chưa mở hoặc cầu nối chưa bật'] } })
    expect(text(await callTool('sketchup_status', {}, api))).toBe('Lỗi 503: SketchUp chưa mở hoặc cầu nối chưa bật')
  })
})

describe('export_model', () => {
  const skp = (filename: string, bytes = 1234) => ({
    body: Buffer.alloc(bytes, 1),
    headers: { 'Content-Type': 'application/vnd.sketchup.skp', 'Content-Disposition': `attachment; filename="${filename}"` },
  })

  it('POST /api/v1/sketchup/export, trả tên file + số byte, không trả nội dung', async () => {
    const api = new FakeApi(skp('tu-ao-20261218-101010.skp'))
    const result = await callTool('export_model', { format: 'skp', name: 'Tủ áo' }, api)
    expect(api.calls).toEqual([
      {
        method: 'POST',
        path: '/api/v1/sketchup/export',
        options: { body: { format: 'skp', name: 'Tủ áo' }, timeoutMs: 130_000 },
      },
    ])
    expect(result.isError).toBeFalsy()
    expect(JSON.parse(text(result))).toEqual({
      format: 'skp',
      filename: 'tu-ao-20261218-101010.skp',
      bytes: 1234,
      saved_copy: '~/Documents/AI-Furniture/exports/tu-ao-20261218-101010.skp (trên máy chạy SketchUp)',
    })
  })

  it('design_id đặt tên theo thiết kế đã lưu', async () => {
    const api = new FakeApi(skp('tu-ao-dong-20261218-101010.dae'))
    await callTool('export_model', { format: 'dae', design_id: 4 }, api)
    expect(api.calls[0]!.options.body).toEqual({ format: 'dae', design_id: 4 })
  })

  it.each(['../../etc/passwd', 'a.skp.exe', 'TU-AO.skp', 'tu-ao.png', ''])('tên file xấu %j từ API → lỗi', async (name) => {
    const result = await callTool('export_model', { format: 'skp' }, new FakeApi(skp(name)))
    expect(result.isError).toBe(true)
    expect(text(result)).toMatch(/không hợp lệ/)
  })

  it.each([
    [{}],
    [{ format: 'obj' }],
    [{ format: 'skp', path: '/tmp/x.skp' }],
    [{ format: 'skp', filename: 'x' }],
    [{ format: 'skp', name: 'x'.repeat(101) }],
    [{ format: 'skp', design_id: 1, name: 'x' }],
  ])('tham số sai %j bị từ chối', async (args) => {
    const api = new FakeApi()
    expect((await callTool('export_model', args, api)).isError).toBe(true)
    expect(api.calls).toEqual([])
  })

  it('model rỗng → lỗi 409 của API', async () => {
    const api = new FakeApi({ status: 409, json: { ok: false, errors: ['Model chưa có món nội thất nào'] } })
    expect(text(await callTool('export_model', { format: 'png' }, api))).toBe('Lỗi 409: Model chưa có món nội thất nào')
  })

  it('ghi bản sao, không phá huỷ', () => {
    expect(findTool('export_model').annotations).toMatchObject({ readOnlyHint: false, destructiveHint: false })
  })
})

describe('capture_view', () => {
  const PNG = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.from('anh')])

  it('POST /api/v1/sketchup/capture {} → nội dung image/png', async () => {
    const b64 = PNG.toString('base64')
    const api = new FakeApi({ json: { ok: true, format: 'png', bytes: PNG.length, image_base64: b64 } })
    const result = await callTool('capture_view', {}, api)
    expect(api.calls).toEqual([
      { method: 'POST', path: '/api/v1/sketchup/capture', options: { body: {}, timeoutMs: 70_000 } },
    ])
    expect(result.isError).toBeFalsy()
    expect(result.content[0]).toEqual({ type: 'image', data: b64, mimeType: 'image/png' })
    expect(result.content[1]).toMatchObject({ type: 'text' })
  })

  it('ảnh không phải PNG → lỗi', async () => {
    const api = new FakeApi({ json: { ok: true, format: 'png', bytes: 3, image_base64: Buffer.from('GIF').toString('base64') } })
    const result = await callTool('capture_view', {}, api)
    expect(result.isError).toBe(true)
  })

  it('chưa kết nối → lỗi 503', async () => {
    const api = new FakeApi({ status: 503, json: { ok: false, errors: ['SketchUp chưa mở hoặc cầu nối chưa bật'] } })
    expect(text(await callTool('capture_view', {}, api))).toBe('Lỗi 503: SketchUp chưa mở hoặc cầu nối chưa bật')
  })

  it('chỉ đọc', () => {
    expect(findTool('capture_view').annotations).toMatchObject({ readOnlyHint: true, destructiveHint: false })
  })
})

describe('đủ 11 tool', () => {
  it('đúng danh sách FR-49 + get_drawing_pdf (D35)', () => {
    expect(TOOLS.map((t) => t.name).sort()).toEqual([
      'build_in_sketchup',
      'capture_view',
      'delete_sketchup_furniture',
      'export_model',
      'get_design',
      'get_drawing_pdf',
      'list_designs',
      'list_furniture_types',
      'list_sketchup_furniture',
      'preview_design',
      'sketchup_status',
    ])
  })
})

describe('get_drawing_pdf', () => {
  // PDF tối giản 2 trang (đủ để đếm /Type /Page, không phải /Pages).
  const PDF = Buffer.from(
    '%PDF-1.4\n1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n2 0 obj << /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 >> endobj\n' +
      '3 0 obj << /Type /Page /Parent 2 0 R >> endobj\n4 0 obj <</Type/Page/Parent 2 0 R>> endobj\n%%EOF\n',
    'latin1',
  )
  const pdf = (disposition = `attachment; filename="ban-ve.pdf"; filename*=UTF-8''T%E1%BB%A7%20%C3%A1o%20-%20b%E1%BA%A3n%20v%E1%BA%BD.pdf`) => ({
    body: PDF,
    headers: { 'Content-Type': 'application/pdf', 'Content-Disposition': disposition },
  })

  it('chỉ đọc, schema chặt', () => {
    const def = findTool('get_drawing_pdf')
    expect(def.annotations).toMatchObject({ readOnlyHint: true, destructiveHint: false, openWorldHint: false })
  })

  it('design_id → GET /api/v1/designs/:id/drawing.pdf, khổ mặc định a3; trả tên file, số byte, số trang và PDF dạng resource', async () => {
    const api = new FakeApi(pdf())
    const result = await callTool('get_drawing_pdf', { design_id: 7 }, api)
    expect(api.calls).toEqual([
      {
        method: 'GET',
        path: '/api/v1/designs/7/drawing.pdf',
        options: { query: { paper: 'a3' }, accept: 'application/pdf', maxBytes: 16 * 1024 * 1024 },
      },
    ])
    expect(result.isError).toBeFalsy()
    const [info, resource] = result.content as Array<Record<string, any>>
    expect(JSON.parse(info!.text)).toEqual({ filename: 'Tủ áo - bản vẽ.pdf', paper: 'a3', bytes: PDF.length, pages: 2 })
    expect(resource).toEqual({
      type: 'resource',
      resource: {
        uri: 'ai-furniture://drawing/design-7-a3.pdf',
        mimeType: 'application/pdf',
        blob: PDF.toString('base64'),
      },
    })
  })

  it('spec → POST /api/v1/drawing.pdf với paper a4 trong query', async () => {
    const api = new FakeApi(pdf())
    const result = await callTool('get_drawing_pdf', { spec: WARDROBE, paper: 'a4' }, api)
    expect(api.calls[0]).toEqual({
      method: 'POST',
      path: '/api/v1/drawing.pdf',
      options: { body: { spec: WARDROBE }, query: { paper: 'a4' }, accept: 'application/pdf', maxBytes: 16 * 1024 * 1024 },
    })
    const [, resource] = result.content as Array<Record<string, any>>
    expect(resource!.resource.uri).toBe('ai-furniture://drawing/spec-a4.pdf')
  })

  it('tên file lạ trong filename* → dùng tên ASCII dự phòng', async () => {
    const bad = `attachment; filename="ban-ve.pdf"; filename*=UTF-8''..%2F..%2Fetc%2Fpasswd`
    const result = await callTool('get_drawing_pdf', { design_id: 1 }, new FakeApi(pdf(bad)))
    expect(JSON.parse(text(result as any).split('\n{')[0]!)).toMatchObject({ filename: 'ban-ve.pdf' })
  })

  it('thân không phải PDF → lỗi', async () => {
    const result = await callTool('get_drawing_pdf', { design_id: 1 }, new FakeApi({ body: Buffer.from('<html>') }))
    expect(result.isError).toBe(true)
    expect(text(result as any)).toMatch(/PDF không hợp lệ/)
  })

  it('API lỗi → isError kèm thông báo', async () => {
    const api = new FakeApi({ status: 404, json: { ok: false, errors: ['Không tìm thấy thiết kế'] } })
    const result = await callTool('get_drawing_pdf', { design_id: 99 }, api)
    expect(result.isError).toBe(true)
    expect(text(result as any)).toBe('Lỗi 404: Không tìm thấy thiết kế')
  })

  it.each([
    [{}],
    [{ design_id: 1, spec: WARDROBE }],
    [{ design_id: 1, paper: 'a5' }],
    [{ design_id: 0 }],
    [{ spec: WARDROBE, path: '/tmp/x.pdf' }],
    [{ spec: 'x' }],
  ])('tham số sai %j bị từ chối, không gọi API', async (args) => {
    const api = new FakeApi(pdf())
    expect((await callTool('get_drawing_pdf', args, api)).isError).toBe(true)
    expect(api.calls).toEqual([])
  })
})
