import { describe, expect, it } from 'vitest'
import { apiBaseUrl, DEFAULT_API_URL } from '../src/config.ts'

describe('apiBaseUrl', () => {
  it('mặc định là API dev trên 127.0.0.1:4567', () => {
    expect(apiBaseUrl({})).toBe('http://127.0.0.1:4567')
    expect(DEFAULT_API_URL).toBe('http://127.0.0.1:4567')
  })

  it.each([
    ['http://127.0.0.1:4567', 'http://127.0.0.1:4567'],
    ['http://localhost:5000/', 'http://localhost:5000'],
    ['http://[::1]:4567', 'http://[::1]:4567'],
    ['  http://127.0.0.1:4567  ', 'http://127.0.0.1:4567'],
  ])('nhận địa chỉ loopback %s', (raw, expected) => {
    expect(apiBaseUrl({ AI_FURNITURE_API_URL: raw })).toBe(expected)
  })

  it.each([
    'https://127.0.0.1:4567',
    'http://192.168.1.5:4567',
    'http://example.com:4567',
    'http://127.0.0.1.example.com',
    'http://user:pw@127.0.0.1:4567',
    'http://127.0.0.1:4567/api',
    'http://127.0.0.1:4567?x=1',
    'file:///etc/passwd',
    'không phải url',
  ])('từ chối %s', (raw) => {
    expect(() => apiBaseUrl({ AI_FURNITURE_API_URL: raw })).toThrow(/AI_FURNITURE_API_URL/)
  })

  it('chuỗi rỗng dùng mặc định', () => {
    expect(apiBaseUrl({ AI_FURNITURE_API_URL: '' })).toBe(DEFAULT_API_URL)
  })
})
