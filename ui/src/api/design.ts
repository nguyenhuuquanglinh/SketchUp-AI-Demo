import type { Bounds, FurnitureSpec } from '../types'

export interface DesignResponse {
  ok: boolean
  spec: FurnitureSpec | null
  errors: string[]
  preview?: { panel_count: number; bounds_mm: Bounds | null }
}

/** Gửi mô tả bằng lời lên backend → Claude → FurnitureSpec. */
export async function requestDesign(
  backendUrl: string,
  prompt: string,
  currentSpec: FurnitureSpec | null,
): Promise<DesignResponse> {
  let res: Response
  try {
    res = await fetch(`${backendUrl}/api/design`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ prompt, current_spec: currentSpec }),
    })
  } catch {
    return { ok: false, spec: null, errors: [`Không kết nối được backend ${backendUrl}. Server đã chạy chưa?`] }
  }
  try {
    return (await res.json()) as DesignResponse
  } catch {
    return { ok: false, spec: null, errors: [`Backend trả về lỗi ${res.status}`] }
  }
}
