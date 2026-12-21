// Tích hợp: khởi động MCP server thật qua stdio (node src/index.ts), nói chuyện bằng Client của SDK,
// API AI Furniture giả chạy trên 127.0.0.1 cổng ngẫu nhiên.
import { spawnSync } from 'node:child_process'
import { createServer, type IncomingMessage, type Server } from 'node:http'
import type { AddressInfo } from 'node:net'
import { fileURLToPath } from 'node:url'
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'

const ENTRY = fileURLToPath(new URL('../src/index.ts', import.meta.url))

const PNG = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.from('anh')])
const requests: Array<{ method?: string; url?: string; body: string }> = []
let api: Server
let client: Client

const PDF = Buffer.from('%PDF-1.4\n3 0 obj << /Type /Page >> endobj\n%%EOF\n', 'latin1')

function reply(req: IncomingMessage): { status: number; body: unknown; type?: string } {
  if (req.method === 'GET' && req.url === '/api/v1/sketchup/furniture') {
    return { status: 200, body: { ok: true, items: [{ persistent_id: 12, name: 'AI: Tủ áo' }] } }
  }
  if (req.method === 'GET' && req.url === '/api/v1/designs/3/drawing.pdf?paper=a4') {
    return { status: 200, body: PDF, type: 'application/pdf' }
  }
  if (req.method === 'POST' && req.url === '/api/v1/sketchup/capture') {
    return { status: 200, body: { ok: true, format: 'png', bytes: PNG.length, image_base64: PNG.toString('base64') } }
  }
  return { status: 404, body: { ok: false, errors: ['Không có đường dẫn này'] } }
}

beforeAll(async () => {
  api = createServer((req, res) => {
    let body = ''
    req.on('data', (c) => (body += c))
    req.on('end', () => {
      requests.push({ method: req.method, url: req.url, body })
      const { status, body: payload, type } = reply(req)
      res.writeHead(status, { 'Content-Type': type ?? 'application/json' })
      res.end(Buffer.isBuffer(payload) ? payload : JSON.stringify(payload))
    })
  })
  await new Promise<void>((resolve) => api.listen(0, '127.0.0.1', resolve))
  const port = (api.address() as AddressInfo).port

  client = new Client({ name: 'stdio-test', version: '0.0.0' })
  await client.connect(
    new StdioClientTransport({
      command: process.execPath,
      args: [ENTRY],
      env: { PATH: process.env.PATH ?? '', AI_FURNITURE_API_URL: `http://127.0.0.1:${port}` },
      stderr: 'pipe',
    }),
  )
})

afterAll(async () => {
  await client?.close()
  api?.closeAllConnections()
  await new Promise((resolve) => api?.close(resolve))
})

describe('MCP server qua stdio', () => {
  it('initialize: tên ai-furniture, có khả năng tools', () => {
    expect(client.getServerVersion()).toMatchObject({ name: 'ai-furniture', version: '0.1.0' })
    expect(client.getServerCapabilities()?.tools).toBeDefined()
  })

  it('tools/list: 11 tool, schema chặt, delete có destructiveHint', async () => {
    const { tools } = await client.listTools()
    expect(tools).toHaveLength(11)
    for (const t of tools) expect(t.inputSchema.additionalProperties).toBe(false)
    const del = tools.find((t) => t.name === 'delete_sketchup_furniture')!
    expect(del.annotations).toMatchObject({ destructiveHint: true, readOnlyHint: false })
    expect(del.inputSchema).toMatchObject({
      type: 'object',
      required: ['persistent_id'],
      additionalProperties: false,
    })
    expect(tools.find((t) => t.name === 'list_sketchup_furniture')!.annotations).toMatchObject({ readOnlyHint: true })
  })

  it('tools/call list_sketchup_furniture gọi API và trả danh sách', async () => {
    const result = await client.callTool({ name: 'list_sketchup_furniture', arguments: {} })
    expect(result.isError).toBeFalsy()
    const content = result.content as Array<{ type: string; text: string }>
    expect(JSON.parse(content[0]!.text)).toEqual({ items: [{ persistent_id: 12, name: 'AI: Tủ áo' }] })
    expect(requests.at(-1)).toMatchObject({ method: 'GET', url: '/api/v1/sketchup/furniture' })
  })

  it('tools/call capture_view trả nội dung image/png', async () => {
    const result = await client.callTool({ name: 'capture_view', arguments: {} })
    expect(result.isError).toBeFalsy()
    expect((result.content as unknown[])[0]).toEqual({ type: 'image', data: PNG.toString('base64'), mimeType: 'image/png' })
    expect(requests.at(-1)).toMatchObject({ method: 'POST', url: '/api/v1/sketchup/capture', body: '{}' })
  })

  // SDK 1.32.3 chấp nhận khối resource có blob (EmbeddedResource) trong kết quả tool.
  it('tools/call get_drawing_pdf trả thông tin + PDF dạng resource', async () => {
    const result = await client.callTool({ name: 'get_drawing_pdf', arguments: { design_id: 3, paper: 'a4' } })
    expect(result.isError).toBeFalsy()
    const content = result.content as Array<Record<string, any>>
    expect(JSON.parse(content[0]!.text)).toMatchObject({ paper: 'a4', bytes: PDF.length, pages: 1 })
    expect(content[1]).toEqual({
      type: 'resource',
      resource: { uri: 'ai-furniture://drawing/design-3-a4.pdf', mimeType: 'application/pdf', blob: PDF.toString('base64') },
    })
    expect(requests.at(-1)).toMatchObject({ method: 'GET', url: '/api/v1/designs/3/drawing.pdf?paper=a4' })
  })

  it('tham số sai bị SDK từ chối (isError), không tới API', async () => {
    const before = requests.length
    const result = await client.callTool({ name: 'delete_sketchup_furniture', arguments: { persistent_id: -1 } })
    expect(result.isError).toBe(true)
    expect(requests.length).toBe(before)
  })
})

describe('khởi động với API URL ngoài máy', () => {
  it('thoát mã 1, báo lỗi ra stderr, không in gì ra stdout', () => {
    const run = spawnSync(process.execPath, [ENTRY], {
      env: { PATH: process.env.PATH ?? '', AI_FURNITURE_API_URL: 'http://192.168.1.5:4567' },
      input: '',
      encoding: 'utf8',
      timeout: 10000,
    })
    expect(run.status).toBe(1)
    expect(run.stdout).toBe('')
    expect(run.stderr).toMatch(/AI_FURNITURE_API_URL="http:\/\/192.168.1.5:4567" không dùng được/)
  })
})
