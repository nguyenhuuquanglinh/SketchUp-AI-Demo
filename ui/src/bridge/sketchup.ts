import type { BuildResult, FurnitureSpec, HostConfig, PreviewResult } from '../types'

/**
 * Cầu nối JS ↔ Ruby.
 *
 * - Trong SketchUp: gọi window.sketchup.<callback>(json); Ruby trả kết quả qua
 *   window.AICabinetBridge.receive({ event, payload }).
 * - Ngoài SketchUp (npm run dev trên trình duyệt): dùng backend Sinatra để
 *   xem trước, còn "Dựng" chỉ ghi log — để phát triển UI không cần mở SketchUp.
 */

type EventName = 'config' | 'preview' | 'build'
type Payloads = { config: HostConfig; preview: PreviewResult; build: BuildResult }

interface SketchupCallbacks {
  ready: () => void
  preview: (json: string) => void
  build: (json: string) => void
  set_backend_url: (url: string) => void
}

declare global {
  interface Window {
    sketchup?: SketchupCallbacks
    AICabinetBridge?: { receive: (msg: { event: EventName; payload: unknown }) => void }
  }
}

const DEFAULT_BACKEND = 'http://localhost:4567'
// Nhiều lời gọi cùng loại có thể chờ cùng lúc (vd React StrictMode gọi effect 2 lần):
// mỗi phản hồi từ Ruby giải quyết lời gọi cũ nhất đang chờ.
const pending: { [K in EventName]: Array<(payload: Payloads[K]) => void> } = {
  config: [],
  preview: [],
  build: [],
}

window.AICabinetBridge = {
  receive({ event, payload }) {
    const resolve = pending[event]?.shift() as ((p: unknown) => void) | undefined
    resolve?.(payload)
  },
}

export const inSketchUp = (): boolean => typeof window.sketchup !== 'undefined'

/** Gọi 1 callback Ruby và chờ sự kiện trả lời cùng tên. */
function call<K extends EventName>(event: K, invoke: () => void, timeoutMs = 30000): Promise<Payloads[K]> {
  return new Promise((resolve, reject) => {
    const queue = pending[event] as Array<(p: Payloads[K]) => void>
    const handler = (p: Payloads[K]) => {
      clearTimeout(timer)
      resolve(p)
    }
    const timer = setTimeout(() => {
      const i = queue.indexOf(handler)
      if (i >= 0) queue.splice(i, 1)
      reject(new Error(`SketchUp không phản hồi (${event})`))
    }, timeoutMs)
    queue.push(handler)
    invoke()
  })
}

export async function getConfig(): Promise<HostConfig> {
  if (inSketchUp()) return call('config', () => window.sketchup!.ready())

  const backend = localStorage.getItem('backend_url') ?? DEFAULT_BACKEND
  const res = await fetch(`${backend}/api/defaults`)
  if (!res.ok) throw new Error(`Backend lỗi ${res.status}`)
  return { version: 'dev', sketchup_version: null, backend_url: backend, defaults: await res.json() }
}

export async function preview(spec: FurnitureSpec, backendUrl: string): Promise<PreviewResult> {
  if (inSketchUp()) return call('preview', () => window.sketchup!.preview(JSON.stringify(spec)))

  const res = await fetch(`${backendUrl}/api/validate`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ spec }),
  })
  return res.json()
}

export async function build(spec: FurnitureSpec): Promise<BuildResult> {
  if (inSketchUp()) return call('build', () => window.sketchup!.build(JSON.stringify(spec)), 120000)

  console.info('[mock] build', spec)
  return { ok: false, errors: ['Đang chạy ngoài SketchUp: không dựng được mô hình (chỉ xem trước).'] }
}

export async function setBackendUrl(url: string): Promise<void> {
  if (inSketchUp()) {
    await call('config', () => window.sketchup!.set_backend_url(url))
  } else {
    localStorage.setItem('backend_url', url)
  }
}
