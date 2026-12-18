/** Một trường khác nhau giữa hai spec; `undefined` = không có ở bên đó (null coi như không có). */
export interface SpecChange {
  path: string
  before: unknown
  after: unknown
}

/** Trải phẳng thành {đường dẫn → giá trị lá}: `cabinet.sections[0].shelves`. null / object rỗng không có lá. */
function flatten(value: unknown, path: string, out: Map<string, unknown>): void {
  if (value === null || value === undefined) return
  if (Array.isArray(value)) {
    value.forEach((v, i) => flatten(v, `${path}[${i}]`, out))
    return
  }
  if (typeof value === 'object') {
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) flatten(v, path ? `${path}.${k}` : k, out)
    return
  }
  out.set(path, value)
}

/**
 * Các trường lá khác nhau giữa spec hiện tại và spec đề xuất, theo thứ tự xuất hiện
 * (trường của `before` trước, trường chỉ có ở `after` sau). Không phụ thuộc thứ tự key.
 */
export function specDiff(before: unknown, after: unknown): SpecChange[] {
  const a = new Map<string, unknown>()
  const b = new Map<string, unknown>()
  flatten(before, '', a)
  flatten(after, '', b)
  const paths = [...a.keys(), ...[...b.keys()].filter((k) => !a.has(k))]
  return paths
    .filter((p) => a.get(p) !== b.get(p))
    .map((p) => ({ path: p, before: a.get(p), after: b.get(p) }))
}

/** Giá trị lá → chữ cho bảng thay đổi. */
export function formatValue(value: unknown): string {
  if (value === undefined || value === null) return '—'
  if (typeof value === 'boolean') return value ? 'có' : 'không'
  return String(value)
}
