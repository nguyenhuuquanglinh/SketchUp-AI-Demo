import { useEffect, useRef, useState } from 'react'
import { api } from './api/client'
import { BuiltFurniture } from './components/BuiltFurniture'
import { ChatPanel, type ChatMessage } from './components/ChatPanel'
import { PreviewPanel } from './components/PreviewPanel'
import { SavedDesigns } from './components/SavedDesigns'
import { SpecForm } from './components/SpecForm'
import { StatusBar } from './components/StatusBar'
import { useSketchupStatus } from './hooks/useSketchupStatus'
import type { CatalogEntry, Design, FurnitureSpec, FurnitureType, PreviewResult, Revision } from './types'

/** JSON với key sắp xếp: so sánh spec không phụ thuộc thứ tự key backend trả về. */
const stableJson = (value: unknown): string =>
  JSON.stringify(value, (_k, v: unknown) =>
    v && typeof v === 'object' && !Array.isArray(v)
      ? Object.fromEntries(Object.entries(v as Record<string, unknown>).sort(([a], [b]) => a.localeCompare(b)))
      : v,
  )

export default function App() {
  const status = useSketchupStatus()
  const [catalog, setCatalog] = useState<CatalogEntry[]>([])
  const [catalogError, setCatalogError] = useState<string | null>(null)
  const [spec, setSpec] = useState<FurnitureSpec | null>(null)
  const [preview, setPreview] = useState<PreviewResult | null>(null)
  const [messages, setMessages] = useState<ChatMessage[]>([])
  const [aiBusy, setAiBusy] = useState(false)
  /** Thiết kế đang mở (đã lưu trong DB); null = bản nháp chưa lưu. */
  const [design, setDesign] = useState<Design | null>(null)
  const [designsKey, setDesignsKey] = useState(0)
  const [builtKey, setBuiltKey] = useState(0)
  const [notice, setNotice] = useState<{ text: string; error?: boolean } | null>(null)
  const [busy, setBusy] = useState(false)
  const previewSeq = useRef(0)

  const loadCatalog = () => {
    setCatalogError(null)
    api.catalog().then((r) => {
      if (!r.ok) return setCatalogError(r.errors.join('\n'))
      setCatalog(r.data)
      setSpec((current) => current ?? r.data[0]?.default_spec ?? null)
    })
  }

  useEffect(loadCatalog, [])

  // Xem trước lại mỗi khi spec đổi (chờ 300 ms sau lần gõ cuối).
  useEffect(() => {
    if (!spec) return
    const seq = ++previewSeq.current
    const timer = setTimeout(async () => {
      const r = await api.preview(spec)
      if (seq !== previewSeq.current) return
      setPreview(r.ok ? r.data : { ok: false, errors: r.errors })
    }, 300)
    return () => clearTimeout(timer)
  }, [spec])

  const reloadDesigns = () => setDesignsKey((k) => k + 1)
  const unsaved = design !== null && stableJson(design.spec) !== stableJson(spec)

  const changeType = (type: FurnitureType) => {
    const entry = catalog.find((c) => c.type === type)
    if (entry) setSpec({ ...entry.default_spec, material: spec?.material ?? entry.default_spec.material })
  }

  const askAI = async (prompt: string) => {
    setMessages((m) => [...m, { role: 'user', text: prompt }])
    setAiBusy(true)
    // Đang mở thiết kế đã lưu → AI sửa thiết kế đó (backend dùng spec trong DB).
    // Bản nháp chưa lưu → từ tin nhắn thứ 2 gửi kèm spec hiện tại để AI chỉnh sửa.
    const r = await api.design(prompt, messages.length > 0 ? spec : null, design?.id)
    setAiBusy(false)
    if (!r.ok) {
      setMessages((m) => [...m, { role: 'error', text: r.errors.join('\n') }])
      return
    }
    setSpec(r.data.spec)
    setDesign(r.data.design)
    reloadDesigns()
    setMessages((m) => [
      ...m,
      { role: 'assistant', text: `Đã tạo: ${r.data.spec.name} (đã lưu). Kiểm tra thông số rồi bấm "Dựng trong SketchUp".` },
    ])
  }

  const run = async (task: () => Promise<string | null>) => {
    setBusy(true)
    setNotice(null)
    try {
      const err = await task()
      if (err) setNotice({ text: err, error: true })
    } finally {
      setBusy(false)
    }
  }

  const save = () =>
    run(async () => {
      if (!spec) return null
      const r = design
        ? await api.updateDesign(design.id, { name: spec.name, spec })
        : await api.createDesign(spec.name, spec)
      if (!r.ok) return r.errors.join('\n')
      setDesign(r.data)
      setSpec(r.data.spec)
      reloadDesigns()
      setNotice({ text: `Đã lưu "${r.data.name}".` })
      return null
    })

  const toggleTemplate = () =>
    run(async () => {
      if (!spec) return null
      const r = design
        ? await api.updateDesign(design.id, { name: spec.name, spec, is_template: !design.is_template })
        : await api.createDesign(spec.name, spec, true)
      if (!r.ok) return r.errors.join('\n')
      setDesign(r.data)
      setSpec(r.data.spec)
      reloadDesigns()
      setNotice({ text: r.data.is_template ? `"${r.data.name}" đã thành mẫu.` : `Đã bỏ "${r.data.name}" khỏi mẫu.` })
      return null
    })

  const build = () =>
    run(async () => {
      if (!spec) return null
      setNotice({ text: 'Đang dựng…' })
      const r = await api.build(spec)
      if (!r.ok) {
        status.refresh()
        return r.errors.join('\n')
      }
      setBuiltKey((k) => k + 1)
      setNotice({ text: `Đã dựng ${r.data.panel_count} chi tiết trong SketchUp (Undo 1 lần để xóa).` })
      return null
    })

  const openDesign = (id: number) =>
    run(async () => {
      const r = await api.getDesign(id)
      if (!r.ok) return r.errors.join('\n')
      setDesign(r.data)
      setSpec(r.data.spec)
      setMessages([])
      return null
    })

  const restoreRevision = (rev: Revision) =>
    run(async () => {
      if (!design) return null
      const r = await api.updateDesign(design.id, { spec: rev.spec })
      if (!r.ok) return r.errors.join('\n')
      setDesign(r.data)
      setSpec(r.data.spec)
      reloadDesigns()
      setNotice({ text: 'Đã khôi phục bản cũ (lưu thành bản mới nhất).' })
      return null
    })

  const newDraft = () => {
    setDesign(null)
    setMessages([])
    setSpec(catalog[0]?.default_spec ?? null)
  }

  const connected = status.connected === true
  const buildBlocker = !connected
    ? 'SketchUp chưa kết nối: mở SketchUp, bật cầu nối (Extensions → AI Furniture) với đúng token trong .env'
    : !preview?.ok
      ? 'Spec chưa hợp lệ'
      : undefined

  return (
    <>
      <StatusBar status={status} onRefresh={status.refresh} />
      <main className="layout">
        <aside>
          <button onClick={newDraft}>+ Thiết kế mới</button>
          <SavedDesigns
            catalog={catalog}
            current={design}
            reloadKey={designsKey}
            onOpen={openDesign}
            onDeleted={(id) => design?.id === id && setDesign(null)}
            onRestore={restoreRevision}
          />
          <BuiltFurniture connected={connected} catalog={catalog} reloadKey={builtKey} />
        </aside>

        <div className="center">
          {catalogError && (
            <section className="card errors">
              <p>Không tải được danh mục: {catalogError}</p>
              <button onClick={loadCatalog}>Thử lại</button>
            </section>
          )}

          <ChatPanel messages={messages} busy={aiBusy} onSend={askAI} />

          {spec && <SpecForm spec={spec} catalog={catalog} onChange={setSpec} onTypeChange={changeType} />}

          <PreviewPanel result={preview} />

          <div className="actions">
            <p className="muted">
              {design ? `Đang mở: ${design.name}${design.is_template ? ' (mẫu)' : ''}${unsaved ? ' · có thay đổi chưa lưu' : ''}` : 'Bản nháp chưa lưu'}
            </p>
            <div className="row">
              <button disabled={busy || !spec || !preview?.ok} onClick={save}>
                Lưu
              </button>
              <button disabled={busy || !spec || !preview?.ok} onClick={toggleTemplate}>
                {design?.is_template ? 'Bỏ đánh dấu mẫu' : 'Đánh dấu là mẫu'}
              </button>
              <button className="primary" disabled={busy || buildBlocker !== undefined} title={buildBlocker} onClick={build}>
                Dựng trong SketchUp
              </button>
            </div>
            {buildBlocker && !connected && <p className="muted">{buildBlocker}</p>}
            {notice && <p className={notice.error ? 'error-text' : 'muted'}>{notice.text}</p>}
          </div>
        </div>
      </main>
    </>
  )
}
