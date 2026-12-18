import { describe, expect, it } from 'vitest'
import type { PanelInfo } from '../types'
import { fitCamera, panelToBox, roleStyle, sceneBounds, sizeLabel } from './scene'

function panel(name: string, role: string, pos: number[], size: number[]): PanelInfo {
  return {
    name,
    role,
    material: 'MDF',
    x: pos[0],
    y: pos[1],
    z: pos[2],
    size_x: size[0],
    size_y: size[1],
    size_z: size[2],
  }
}

// Tủ 600 rộng × 580 sâu × 2000 cao: hông trái, hông phải, hậu.
const left = panel('Hông trái', 'side', [0, 0, 0], [18, 580, 2000])
const right = panel('Hông phải', 'side', [582, 0, 0], [18, 580, 2000])
const back = panel('Hậu', 'back', [18, 574, 0], [564, 6, 2000])
const cabinet = [left, right, back]

function close(actual: number[], expected: number[]) {
  expect(actual).toHaveLength(expected.length)
  actual.forEach((v, i) => expect(v).toBeCloseTo(expected[i], 9))
}

describe('sceneBounds', () => {
  it('lấy khối bao nhỏ nhất chứa mọi tấm (mm, trục lõi)', () => {
    const b = sceneBounds(cabinet)
    expect(b).toEqual({ min: [0, 0, 0], max: [600, 580, 2000] })
  })

  it('không có tấm thì trả null', () => {
    expect(sceneBounds([])).toBeNull()
  })
})

describe('panelToBox', () => {
  const b = sceneBounds(cabinet)!

  it('đổi mm sang mét và trục (x, y, z) → (x, z, y) cho kích thước', () => {
    close(panelToBox(left, b).size, [0.018, 2.0, 0.58])
  })

  it('đặt món đồ giữa gốc theo phương ngang, đáy trên sàn', () => {
    // tâm hông trái: x = 9 − 300, cao 1000, sâu: −(290) + 290 = 0
    close(panelToBox(left, b).center, [-0.291, 1.0, 0])
  })

  it('hông trái ở bên trái, hông phải ở bên phải khi nhìn từ trước (không lật gương)', () => {
    expect(panelToBox(left, b).center[0]).toBeLessThan(0)
    expect(panelToBox(right, b).center[0]).toBeGreaterThan(0)
  })

  it('tấm hậu (y lớn) lùi về −Z, mặt trước quay về +Z (phía người xem)', () => {
    const z = panelToBox(back, b).center[2]
    close([z], [-(574 + 3 - 290) / 1000])
    expect(z).toBeLessThan(0)
  })

  it('món đồ không bắt đầu ở gốc vẫn được đưa về giữa, đáy trên sàn', () => {
    // giường: các khối từ z = 100 (chân cao) và x âm
    const slat = panel('Nan', 'slat', [-800, 200, 100], [1600, 80, 20])
    const leg = panel('Chân', 'leg', [-800, 0, 50], [60, 60, 50])
    const bb = sceneBounds([slat, leg])!
    const box = panelToBox(leg, bb)
    // đáy chân (z = 50) là đáy khối bao → Y₃D đáy = 0
    expect(box.center[1] - box.size[1] / 2).toBeCloseTo(0, 9)
    // tâm khối bao theo X là x = 0 → chân ở X₃D = (−800 + 30) / 1000
    expect(box.center[0]).toBeCloseTo(-0.77, 9)
  })
})

describe('roleStyle', () => {
  it('tấm thường màu be đặc như hình chiếu 2D', () => {
    expect(roleStyle('side')).toEqual({ color: '#e9dfcf', opacity: 1 })
    expect(roleStyle('shelf')).toEqual({ color: '#e9dfcf', opacity: 1 })
  })

  it('hậu đậm hơn một chút', () => {
    expect(roleStyle('back')).toEqual({ color: '#d6ccbb', opacity: 1 })
  })

  it('cánh và mặt hộc kéo xanh nhạt, trong 0,75 để thấy bên trong', () => {
    expect(roleStyle('door')).toEqual({ color: '#c8dceb', opacity: 0.75 })
    expect(roleStyle('drawer_front')).toEqual({ color: '#c8dceb', opacity: 0.75 })
  })

  it('mặt đá xám đậm, nệm trắng hơi trong', () => {
    expect(roleStyle('countertop')).toEqual({ color: '#4a4a4a', opacity: 1 })
    expect(roleStyle('mattress')).toEqual({ color: '#ffffff', opacity: 0.85 })
  })

  it('vai trò lạ dùng màu mặc định', () => {
    expect(roleStyle('khong_co')).toEqual({ color: '#e9dfcf', opacity: 1 })
  })
})

describe('fitCamera', () => {
  const b = sceneBounds(cabinet)!
  const dist = (a: number[], c: number[]) => Math.hypot(a[0] - c[0], a[1] - c[1], a[2] - c[2])
  // nửa đường chéo khối bao 0,6 × 2,0 × 0,58 m
  const r = Math.hypot(0.6, 2.0, 0.58) / 2

  it('nhìn vào tâm khối bao (giữa theo ngang, nửa chiều cao)', () => {
    close(fitCamera(b, 40, 1.5).target, [0, 1.0, 0])
  })

  it('đứng phía trước – phải – trên của món đồ', () => {
    const { position, target } = fitCamera(b, 40, 1.5)
    expect(position[0]).toBeGreaterThan(target[0])
    expect(position[1]).toBeGreaterThan(target[1])
    expect(position[2]).toBeGreaterThan(0)
    // nhìn mặt trước nhiều hơn mặt hông
    expect(position[2]).toBeGreaterThan(position[0])
  })

  it('đủ xa để thấy trọn món đồ theo góc nhìn hẹp nhất', () => {
    const wide = fitCamera(b, 40, 2)
    expect(dist(wide.position, wide.target)).toBeGreaterThanOrEqual(r / Math.sin((40 * Math.PI) / 360))
    // khung hẹp (dọc) → góc ngang nhỏ hơn góc dọc → phải lùi xa hơn
    const narrow = fitCamera(b, 40, 0.5)
    const hfov = 2 * Math.atan(Math.tan((40 * Math.PI) / 360) * 0.5)
    expect(dist(narrow.position, narrow.target)).toBeGreaterThanOrEqual(r / Math.sin(hfov / 2))
    expect(dist(narrow.position, narrow.target)).toBeGreaterThan(dist(wide.position, wide.target))
  })

  it('near/far bao trọn món đồ', () => {
    const { position, target, near, far } = fitCamera(b, 40, 1.5)
    const d = dist(position, target)
    expect(near).toBeGreaterThan(0)
    expect(near).toBeLessThan(d - r)
    expect(far).toBeGreaterThan(d + r)
  })
})

describe('sizeLabel', () => {
  it('tên tấm + rộng × sâu × cao theo trục lõi, làm tròn mm', () => {
    expect(sizeLabel(left)).toBe('Hông trái: 18 × 580 × 2000 mm (rộng × sâu × cao)')
    expect(sizeLabel(panel('Cánh', 'door', [0, 0, 0], [297.5, 17.4, 1994.6]))).toBe(
      'Cánh: 298 × 17 × 1995 mm (rộng × sâu × cao)',
    )
  })
})
