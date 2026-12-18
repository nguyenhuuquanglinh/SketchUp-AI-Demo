// Cấu hình MCP server: chỉ một biến môi trường, AI_FURNITURE_API_URL.
// API AI Furniture không có đăng nhập, nên MCP chỉ được nói chuyện với API trên chính máy này (D25).

export const DEFAULT_API_URL = 'http://127.0.0.1:4567'

const LOOPBACK_HOSTS = new Set(['127.0.0.1', 'localhost', '[::1]'])

export class ConfigError extends Error {}

// Đọc URL gốc của API; không phải http://<loopback>[:cổng] thì ném ConfigError (không khởi động).
export function apiBaseUrl(env: Record<string, string | undefined>): string {
  const raw = (env.AI_FURNITURE_API_URL ?? '').trim()
  if (raw === '') return DEFAULT_API_URL

  const reject = (why: string): never => {
    throw new ConfigError(
      `AI_FURNITURE_API_URL="${raw}" không dùng được: ${why}. ` +
        `Chỉ nhận http://127.0.0.1:<cổng>, http://localhost:<cổng> hoặc http://[::1]:<cổng>.`,
    )
  }

  let url: URL
  try {
    url = new URL(raw)
  } catch {
    return reject('không phải URL')
  }
  if (url.protocol !== 'http:') reject('chỉ hỗ trợ http (API chạy trên máy này)')
  if (!LOOPBACK_HOSTS.has(url.hostname)) reject('chỉ cho phép địa chỉ trên chính máy này')
  if (url.username || url.password) reject('không được kèm tài khoản')
  if (url.pathname !== '/' || url.search || url.hash) reject('chỉ ghi gốc, không kèm đường dẫn')
  return url.origin
}
