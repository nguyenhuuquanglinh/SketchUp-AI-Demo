import { useEffect, useRef, useState } from 'react'
import { api } from './api/client'
import { BuiltFurniture } from './components/BuiltFurniture'
import { ChatPanel, type ChatMessage } from './components/ChatPanel'
import { PreviewPanel } from './components/PreviewPanel'
import { SavedDesigns } from './components/SavedDesigns'
import { SpecForm } from './components/SpecForm'
import { StatusBar } from './components/StatusBar'
import { WorkshopManager } from './components/WorkshopManager'
import { OptionsPicker } from './components/OptionsPicker'
import { useSketchupStatus } from './hooks/useSketchupStatus'
import type { CatalogEntry, Design, DesignOption, FurnitureSpec, FurnitureType, PreviewResult, Revision, Workshop } from './types'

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
  const [workshops, setWorkshops] = useState<Workshop[]>([])
  const [workshop, setWorkshop] = useState<Workshop | null>(null)
  const [workshopError, setWorkshopError] = useState<string | null>(null)
  const [managingWorkshops, setManagingWorkshops] = useState(false)

  const loadWorkshops = async () => {
    const [list, active] = await Promise.all([api.listWorkshops(), api.activeWorkshop()])
    if (!list.ok) return setWorkshopError(list.errors.join('\n'))
    if (!active.ok) return setWorkshopError(active.errors.join('\n'))
    setWorkshopError(null)
    setWorkshops(list.data)
    setWorkshop(active.data)
  }

  useEffect(() => {
    void loadWorkshops()
  }, [])

  const switchWorkshop = async (id: number) => {
    const r = await api.activateWorkshop(id)
    if (!r.ok) return setWorkshopError(r.errors.join('\n'))
    // Xem trước và danh sách thiết kế tự chạy lại vì phụ thuộc xưởng đang dùng.
    await loadWorkshops()
  }

  const workshopsChanged = async () => {
    await loadWorkshops()
    reloadDesigns() // xoá xưởng có thể chuyển thiết kế sang xưởng khác
  }

  // Thiết kế mới chỉ dùng vật liệu của xưởng đang dùng; không có thì lấy vật liệu mặc định.
  useEffect(() => {
    if (!workshop || !spec || design) return
    if (workshop.materials.some((m) => m.name === spec.material.name)) return
    const fallback = workshop.materials.find((m) => m.is_default) ?? workshop.materials[0]
    if (fallback) setSpec({ ...spec, material: { ...spec.material, name: fallback.name } })
  }, [workshop, spec, design])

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
      const r = await api.preview(spec, design?.id)
      if (seq !== previewSeq.current) return
      setPreview(r.ok ? r.data : { ok: false, errors: r.errors })
    }, 300)
    return () => clearTimeout(timer)
  }, [spec, design?.id, workshop])

  const reloadDesigns = () => setDesignsKey((k) => k + 1)
  const unsaved = design !== null && stableJson(design.spec) !== stableJson(spec)

  const changeType = (type: FurnitureType) => {
    const entry = catalog.find((c) => c.type === type)
    if (entry) setSpec({ ...entry.default_spec, material: spec?.material ?? entry.default_spec.material })
  }

  const askAI = async (prompt: string) => {
    setMessages((m) => [...m, { role: 'user', text: prompt }])
    setAiBusy(true)
    // Gửi kèm spec đang hiển thị (kể cả sửa tay chưa lưu) để AI chỉnh sửa trên đó;
    // bản nháp mới chưa nhắn gì thì để AI tạo mới.
    const r = await api.design(prompt, design || messages.length > 0 ? spec : null, design?.id)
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
      const r = await api.build(spec, design?.id)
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

  // Phương án được chọn thành bản nháp mới (không ghi đè thiết kế đang mở); các phương án khác bỏ đi.
  const pickOption = (option: DesignOption) => {
    setDesign(null)
    setSpec(option.spec)
    setMessages([
      { role: 'assistant', text: `Đã chọn phương án: ${option.title} (chưa lưu). Sửa thông số nếu cần, rồi Lưu hoặc Dựng.` },
    ])
  }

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
      <StatusBar
        status={status}
        onRefresh={status.refresh}
        workshops={workshops}
        activeWorkshop={workshop}
        workshopError={workshopError}
        onSwitchWorkshop={switchWorkshop}
        onManageWorkshops={() => setManagingWorkshops(true)}
      />
      <main className="layout">
        <aside>
          <button onClick={newDraft}>+ Thiết kế mới</button>
          <SavedDesigns
            catalog={catalog}
            current={design}
            reloadKey={designsKey}
            workshopId={workshop?.id}
            onOpen={openDesign}
            onDeleted={(id) => design?.id === id && setDesign(null)}
            onRestore={restoreRevision}
          />
          <BuiltFurniture connected={connected} catalog={catalog} reloadKey={builtKey} />
        </aside>

        {managingWorkshops ? (
          <div className="center">
            <WorkshopManager
              workshops={workshops}
              active={workshop}
              onSwitch={switchWorkshop}
              onChanged={workshopsChanged}
              onClose={() => setManagingWorkshops(false)}
            />
          </div>
        ) : (
        <div className="center">
          {catalogError && (
            <section className="card errors">
              <p>Không tải được danh mục: {catalogError}</p>
              <button onClick={loadCatalog}>Thử lại</button>
            </section>
          )}

          <ChatPanel messages={messages} busy={aiBusy} onSend={askAI} />

          <OptionsPicker onPick={pickOption} />

          {spec && (
            <SpecForm
              spec={spec} catalog={catalog} onChange={setSpec} onTypeChange={changeType}
              workshop={workshop}
              design={design}
              appliedMaterial={preview?.ok ? preview.spec?.material : undefined}
            />
          )}

          <PreviewPanel result={preview} designId={design?.id} />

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
        )}
      </main>
    </>
  )
}
