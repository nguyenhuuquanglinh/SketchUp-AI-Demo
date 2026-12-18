import { describe, expect, it } from 'vitest'
import { formatValue, specDiff } from './specDiff'

const base = {
  type: 'wardrobe',
  name: 'Tủ áo',
  cabinet: {
    width: 1200,
    height: 2000,
    countertop: false,
    sections: [
      { width_ratio: 1, shelves: 3, doors: 2 },
      { width_ratio: 1, shelves: 1, doors: 1 },
    ],
  },
  bed: null,
}

const clone = <T>(v: T): T => JSON.parse(JSON.stringify(v)) as T

describe('specDiff', () => {
  it('returns nothing for equal specs regardless of key order', () => {
    const reordered = { bed: null, cabinet: { ...base.cabinet }, name: 'Tủ áo', type: 'wardrobe' }
    expect(specDiff(base, reordered)).toEqual([])
  })

  it('lists changed leaves by dotted path with array indexes', () => {
    const after = clone(base)
    after.cabinet.height = 2200
    after.cabinet.sections[1].shelves = 2
    expect(specDiff(base, after)).toEqual([
      { path: 'cabinet.height', before: 2000, after: 2200 },
      { path: 'cabinet.sections[1].shelves', before: 1, after: 2 },
    ])
  })

  it('reports added and removed array items and keys with undefined on the missing side', () => {
    const after = clone(base) as Record<string, unknown> & typeof base
    after.cabinet.sections.pop()
    ;(after as Record<string, unknown>).notes = ['mới']
    const diff = specDiff(base, after)
    expect(diff).toContainEqual({ path: 'cabinet.sections[1].shelves', before: 1, after: undefined })
    expect(diff).toContainEqual({ path: 'notes[0]', before: undefined, after: 'mới' })
  })

  it('treats null vs object as a change of the whole value', () => {
    const after = { ...clone(base), bed: { width: 1600 } }
    expect(specDiff(base, after)).toEqual([{ path: 'bed.width', before: undefined, after: 1600 }])
    expect(specDiff(after, base)).toEqual([{ path: 'bed.width', before: 1600, after: undefined }])
  })

  it('detects type changes of leaves', () => {
    const after = clone(base)
    ;(after.cabinet as Record<string, unknown>).countertop = 'false'
    expect(specDiff(base, after)).toEqual([{ path: 'cabinet.countertop', before: false, after: 'false' }])
  })
})

describe('formatValue', () => {
  it('formats leaves for the diff table', () => {
    expect(formatValue(undefined)).toBe('—')
    expect(formatValue(null)).toBe('—')
    expect(formatValue(true)).toBe('có')
    expect(formatValue(false)).toBe('không')
    expect(formatValue(1200)).toBe('1200')
    expect(formatValue('#F2F0EB')).toBe('#F2F0EB')
  })
})
