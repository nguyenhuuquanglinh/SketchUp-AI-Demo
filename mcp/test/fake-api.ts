// API giả cho test tool: ghi lại lời gọi, trả phản hồi dựng sẵn.
import { ApiResponse, ApiUnavailable, type Api, type CallOptions, type Method } from '../src/http.ts'

export interface RecordedCall {
  method: Method
  path: string
  options: CallOptions
}

type Reply = { status?: number; json?: unknown; body?: Buffer; headers?: Record<string, string> } | Error

export class FakeApi implements Api {
  readonly baseUrl = 'http://127.0.0.1:4567'
  readonly calls: RecordedCall[] = []
  private reply: Reply

  constructor(reply: Reply = { json: { ok: true } }) {
    this.reply = reply
  }

  respond(reply: Reply): this {
    this.reply = reply
    return this
  }

  async call(method: Method, path: string, options: CallOptions = {}): Promise<ApiResponse> {
    this.calls.push({ method, path, options })
    const reply = this.reply
    if (reply instanceof Error) throw reply
    const body = reply.body ?? Buffer.from(JSON.stringify(reply.json ?? {}), 'utf8')
    const headers = Object.fromEntries(Object.entries(reply.headers ?? {}).map(([k, v]) => [k.toLowerCase(), v]))
    return new ApiResponse(reply.status ?? 200, headers, body)
  }
}

export const unavailable = () => new ApiUnavailable('Không kết nối được API AI Furniture ở http://127.0.0.1:4567')
