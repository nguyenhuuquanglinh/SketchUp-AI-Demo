import { useCallback, useEffect, useRef, useState } from 'react'
import { requestDesign } from './api/design'
import * as bridge from './bridge/sketchup'
import { ChatPanel, type ChatMessage } from './components/ChatPanel'
import { PreviewPanel } from './components/PreviewPanel'
import { SpecForm } from './components/SpecForm'
import type { FurnitureSpec, FurnitureType, HostConfig, PreviewResult } from './types'

export default function App() {
  const [config, setConfig] = useState<HostConfig | null>(null)
  const [configError, setConfigError] = useState<string | null>(null)
  const [spec, setSpec] = useState<FurnitureSpec | null>(null)
  const [preview, setPreview] = useState<PreviewResult | null>(null)
  const [messages, setMessages] = useState<ChatMessage[]>([])
  const [aiBusy, setAiBusy] = useState(false)
  const [buildStatus, setBuildStatus] = useState<string | null>(null)
  const previewSeq = useRef(0)

  const loadConfig = useCallback(() => {
    setConfigError(null)
    bridge
      .getConfig()
      .then((cfg) => {
        setConfig(cfg)
        setSpec((current) => current ?? cfg.defaults.wardrobe)
      })
      .catch((e: Error) => setConfigError(e.message))
  }, [])

  useEffect(loadConfig, [loadConfig])

  // Xem trước lại mỗi khi spec đổi (chờ 300 ms sau lần gõ cuối).
  useEffect(() => {
    if (!spec || !config) return
    const seq = ++previewSeq.current
    const timer = setTimeout(() => {
      bridge
        .preview(spec, config.backend_url)
        .then((r) => seq === previewSeq.current && setPreview(r))
        .catch((e: Error) => setPreview({ ok: false, errors: [e.message] }))
    }, 300)
    return () => clearTimeout(timer)
  }, [spec, config])

  const changeType = (type: FurnitureType) => {
    if (config) setSpec({ ...config.defaults[type], material: spec?.material ?? config.defaults[type].material })
  }

  const askAI = async (prompt: string) => {
    if (!config) return
    setMessages((m) => [...m, { role: 'user', text: prompt }])
    setAiBusy(true)
    // Từ tin nhắn thứ 2 trở đi, gửi kèm spec hiện tại để AI chỉnh sửa thay vì làm mới.
    const res = await requestDesign(config.backend_url, prompt, messages.length > 0 ? spec : null)
    setAiBusy(false)
    if (res.ok && res.spec) {
      setSpec(res.spec)
      setMessages((m) => [...m, { role: 'assistant', text: `Đã tạo: ${res.spec!.name}. Kiểm tra thông số rồi bấm "Dựng".` }])
    } else {
      setMessages((m) => [...m, { role: 'error', text: res.errors.join('\n') }])
    }
  }

  const buildInSketchUp = async () => {
    if (!spec) return
    setBuildStatus('Đang dựng…')
    try {
      const r = await bridge.build(spec)
      setBuildStatus(r.ok ? `Đã dựng ${r.panel_count} chi tiết trong SketchUp (Undo 1 lần để xóa).` : r.errors.join('\n'))
    } catch (e) {
      setBuildStatus((e as Error).message)
    }
  }

  const editBackend = async () => {
    const url = window.prompt('URL backend AI', config?.backend_url)
    if (!url) return
    await bridge.setBackendUrl(url)
    loadConfig()
  }

  return (
    <main>
      <header>
        <h1>AI Furniture</h1>
        <span className="muted">
          {config ? `v${config.version}${config.sketchup_version ? ` · SketchUp ${config.sketchup_version}` : ' · trình duyệt'}` : ''}
        </span>
        <button className="link" onClick={editBackend} title={config?.backend_url}>
          Backend
        </button>
      </header>

      {configError && (
        <section className="card errors">
          <p>Không tải được cấu hình: {configError}</p>
          <button onClick={loadConfig}>Thử lại</button>
        </section>
      )}

      <ChatPanel messages={messages} busy={aiBusy} onSend={askAI} />

      {spec && <SpecForm spec={spec} onChange={setSpec} onTypeChange={changeType} />}

      <PreviewPanel result={preview} />

      <div className="actions">
        <button className="primary big" disabled={!preview?.ok} onClick={buildInSketchUp}>
          Dựng trong SketchUp
        </button>
        {buildStatus && <p className="muted">{buildStatus}</p>}
      </div>
    </main>
  )
}
