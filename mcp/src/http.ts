// Gọi API AI Furniture trên máy này bằng node:http.
// Không dùng fetch: tự quyết header (không gửi Origin — API chặn Origin lạ), đếm byte khi đọc để chặn trần.
import { request, type IncomingHttpHeaders } from 'node:http'

export type Method = 'GET' | 'POST' | 'DELETE'

export interface CallOptions {
  body?: unknown
  query?: Record<string, string | undefined>
  timeoutMs?: number
  maxBytes?: number
  accept?: string // mặc định application/json; tool bản vẽ dùng application/pdf
}

export const DEFAULT_TIMEOUT_MS = 30_000
export const DEFAULT_MAX_BYTES = 32 * 1024 * 1024

// Chỉ ký tự an toàn cho đường dẫn; phần biến (id) đã là số nguyên dương trước khi tới đây.
// Đuôi duy nhất được phép là .pdf ở cuối (route bản vẽ drawing.pdf).
const SAFE_PATH = /^\/api\/v1(\/[a-z0-9-]+)+(\.pdf)?$/

export class ApiUnavailable extends Error {}

export class ApiResponse {
  readonly status: number
  readonly body: Buffer
  private readonly headers: IncomingHttpHeaders

  constructor(status: number, headers: IncomingHttpHeaders, body: Buffer) {
    this.status = status
    this.headers = headers
    this.body = body
  }

  header(name: string): string | undefined {
    const value = this.headers[name.toLowerCase()]
    return Array.isArray(value) ? value[0] : value
  }

  // Thân JSON; không phải JSON thì undefined.
  json(): unknown {
    try {
      return JSON.parse(this.body.toString('utf8'))
    } catch {
      return undefined
    }
  }
}

export interface Api {
  readonly baseUrl: string
  call(method: Method, path: string, options?: CallOptions): Promise<ApiResponse>
}

const seconds = (ms: number) => (ms / 1000).toLocaleString('vi-VN')

export class HttpApi implements Api {
  readonly baseUrl: string

  constructor(baseUrl: string) {
    this.baseUrl = baseUrl
  }

  call(method: Method, path: string, options: CallOptions = {}): Promise<ApiResponse> {
    if (!SAFE_PATH.test(path)) return Promise.reject(new Error(`Đường dẫn API không hợp lệ: ${path}`))

    const { body, query, timeoutMs = DEFAULT_TIMEOUT_MS, maxBytes = DEFAULT_MAX_BYTES, accept = 'application/json' } = options
    const url = new URL(path, this.baseUrl)
    for (const [key, value] of Object.entries(query ?? {})) {
      if (value !== undefined) url.searchParams.set(key, value)
    }
    const payload = body === undefined ? undefined : Buffer.from(JSON.stringify(body), 'utf8')
    const headers: Record<string, string | number> = { Accept: accept }
    if (payload) {
      headers['Content-Type'] = 'application/json'
      headers['Content-Length'] = payload.length
    }

    return new Promise((resolve, reject) => {
      const fail = (message: string) => reject(new ApiUnavailable(message))
      const req = request(url, { method, headers, timeout: timeoutMs }, (res) => {
        const chunks: Buffer[] = []
        let size = 0
        res.on('data', (chunk: Buffer) => {
          size += chunk.length
          if (size > maxBytes) {
            req.destroy()
            fail(`Phản hồi của API lớn hơn giới hạn ${Math.floor(maxBytes / 1024 / 1024)} MiB`)
            return
          }
          chunks.push(chunk)
        })
        res.on('end', () => resolve(new ApiResponse(res.statusCode ?? 0, res.headers, Buffer.concat(chunks))))
        res.on('error', () => fail('Mất kết nối với API AI Furniture giữa chừng'))
      })
      req.on('timeout', () => {
        req.destroy()
        fail(`API AI Furniture không trả lời sau quá ${seconds(timeoutMs)} giây`)
      })
      req.on('error', () =>
        fail(`Không kết nối được API AI Furniture ở ${this.baseUrl}: chạy \`make up\` trong thư mục dự án rồi thử lại`),
      )
      req.end(payload)
    })
  }
}
