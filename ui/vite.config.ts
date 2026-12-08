import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// UI chạy trên trình duyệt (Docker cổng 5173), chỉ gọi backend qua /api.
// Trong Docker, API_PROXY_TARGET=http://api:4567; chạy ngoài Docker thì mặc định localhost.
// changeOrigin: false giữ Host gốc (localhost:5173) — Sinatra 4 chặn Host lạ như "api:4567".
export default defineConfig({
  plugins: [react()],
  base: '/',
  server: {
    port: 5173,
    strictPort: true,
    proxy: {
      '/api': { target: process.env.API_PROXY_TARGET ?? 'http://localhost:4567', changeOrigin: false },
    },
  },
})
