import { createServer, type IncomingMessage, type Server, type ServerResponse } from 'node:http'
import type { AddressInfo } from 'node:net'
import { afterEach, describe, expect, it } from 'vitest'
import { ApiUnavailable, HttpApi } from '../src/http.ts'

type Handler = (req: IncomingMessage, body: string, res: ServerResponse) => void

let server: Server | undefined

async function stubApi(handler: Handler): Promise<string> {
  server = createServer((req, res) => {
    let body = ''
    req.on('data', (c) => (body += c))
    req.on('end', () => handler(req, body, res))
  })
  await new Promise<void>((resolve) => server!.listen(0, '127.0.0.1', resolve))
  return `http://127.0.0.1:${(server!.address() as AddressInfo).port}`
}

afterEach(async () => {
  if (!server) return
  server.closeAllConnections()
  await new Promise((resolve) => server!.close(resolve))
  server = undefined
})

describe('HttpApi', () => {
  it('GET gửi Accept JSON, không gửi Origin, kèm query', async () => {
    let seen: IncomingMessage | undefined
    const base = await stubApi((req, _body, res) => {
      seen = req
      res.setHeader('Content-Type', 'application/json')
      res.end('{"ok":true}')
    })
    const res = await new HttpApi(base).call('GET', '/api/v1/designs', { query: { q: 'tủ áo', type: undefined } })
    expect(res.status).toBe(200)
    expect(res.json()).toEqual({ ok: true })
    expect(seen!.url).toBe('/api/v1/designs?q=t%E1%BB%A7+%C3%A1o')
    expect(seen!.headers.accept).toBe('application/json')
    expect(seen!.headers.origin).toBeUndefined()
  })

  it('POST gửi body JSON với Content-Type application/json', async () => {
    let seen: { method?: string; type?: string; body: string } = { body: '' }
    const base = await stubApi((req, body, res) => {
      seen = { method: req.method, type: req.headers['content-type'], body }
      res.end('{}')
    })
    await new HttpApi(base).call('POST', '/api/v1/preview', { body: { spec: { type: 'wardrobe' } } })
    expect(seen).toEqual({ method: 'POST', type: 'application/json', body: '{"spec":{"type":"wardrobe"}}' })
  })

  it('trả nguyên mã lỗi HTTP và header (không ném)', async () => {
    const base = await stubApi((_req, _body, res) => {
      res.writeHead(422, { 'Content-Disposition': 'attachment; filename="a.skp"' })
      res.end('{"ok":false,"errors":["sai"]}')
    })
    const res = await new HttpApi(base).call('DELETE', '/api/v1/sketchup/furniture/1')
    expect(res.status).toBe(422)
    expect(res.header('content-disposition')).toBe('attachment; filename="a.skp"')
    expect(res.json()).toEqual({ ok: false, errors: ['sai'] })
  })

  it('json() trả undefined khi thân không phải JSON', async () => {
    const base = await stubApi((_req, _body, res) => res.end('<html>'))
    expect((await new HttpApi(base).call('GET', '/api/v1/health')).json()).toBeUndefined()
  })

  it('API chưa chạy → ApiUnavailable hướng dẫn make up', async () => {
    const base = await stubApi((_req, _body, res) => res.end())
    server!.close()
    await new Promise((r) => setTimeout(r, 20))
    await expect(new HttpApi(base).call('GET', '/api/v1/health')).rejects.toThrow(
      new ApiUnavailable(`Không kết nối được API AI Furniture ở ${base}: chạy \`make up\` trong thư mục dự án rồi thử lại`),
    )
  })

  it('quá thời gian chờ → ApiUnavailable', async () => {
    const base = await stubApi(() => {})
    await expect(new HttpApi(base).call('GET', '/api/v1/health', { timeoutMs: 100 })).rejects.toThrow(
      /quá 0,1 giây/,
    )
  })

  it('thân lớn hơn trần → ApiUnavailable', async () => {
    const base = await stubApi((_req, _body, res) => res.end('x'.repeat(2000)))
    await expect(new HttpApi(base).call('GET', '/api/v1/health', { maxBytes: 1000 })).rejects.toThrow(
      /lớn hơn giới hạn/,
    )
  })

  it('chỉ nhận đường dẫn /api/v1/...', async () => {
    const api = new HttpApi('http://127.0.0.1:1')
    await expect(api.call('GET', 'http://evil/api/v1/x')).rejects.toThrow(/Đường dẫn API không hợp lệ/)
    await expect(api.call('GET', '/api/v1/../../etc')).rejects.toThrow(/Đường dẫn API không hợp lệ/)
    await expect(api.call('GET', '/api/v1/designs/1/drawing.exe')).rejects.toThrow(/Đường dẫn API không hợp lệ/)
    await expect(api.call('GET', '/api/v1/drawing.pdf/x')).rejects.toThrow(/Đường dẫn API không hợp lệ/)
  })

  it('nhận đường dẫn kết thúc bằng .pdf và gửi Accept theo tuỳ chọn', async () => {
    let seen: IncomingMessage | undefined
    const base = await stubApi((req, _body, res) => {
      seen = req
      res.setHeader('Content-Type', 'application/pdf')
      res.end('%PDF-1.4')
    })
    const res = await new HttpApi(base).call('GET', '/api/v1/designs/3/drawing.pdf', {
      query: { paper: 'a4' },
      accept: 'application/pdf',
    })
    expect(res.status).toBe(200)
    expect(res.body.toString()).toBe('%PDF-1.4')
    expect(seen!.url).toBe('/api/v1/designs/3/drawing.pdf?paper=a4')
    expect(seen!.headers.accept).toBe('application/pdf')
  })
})
