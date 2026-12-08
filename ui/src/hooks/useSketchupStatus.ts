import { useCallback, useEffect, useRef, useState } from 'react'
import { api } from '../api/client'

export interface SketchupStatus {
  /** null = chưa hỏi lần nào */
  connected: boolean | null
  version?: string
  sketchupVersion?: string
  message?: string
}

const POLL_MS = 5000

/** Hỏi backend mỗi 5 giây xem cầu nối trong SketchUp có đang trả lời không. */
export function useSketchupStatus(): SketchupStatus & { refresh: () => void } {
  const [status, setStatus] = useState<SketchupStatus>({ connected: null })

  // Lần hỏi trước chưa xong (SketchUp bận) thì bỏ qua lượt này, tránh dồn request.
  const inFlight = useRef(false)

  const refresh = useCallback(async () => {
    if (inFlight.current) return
    inFlight.current = true
    const r = await api.sketchupStatus().finally(() => {
      inFlight.current = false
    })
    setStatus(
      r.ok
        ? { connected: true, version: r.data.version, sketchupVersion: r.data.sketchup_version }
        : { connected: false, message: r.errors[0] },
    )
  }, [])

  useEffect(() => {
    void refresh()
    const timer = setInterval(() => void refresh(), POLL_MS)
    return () => clearInterval(timer)
  }, [refresh])

  return { ...status, refresh: () => void refresh() }
}
