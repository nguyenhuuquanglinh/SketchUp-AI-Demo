import { defineConfig } from 'vitest/config'

// Test MCP server: unit (HTTP giả) + tích hợp stdio (API giả trên 127.0.0.1) — chạy trong `make test`.
export default defineConfig({
  test: {
    environment: 'node',
    include: ['test/**/*.test.ts'],
    testTimeout: 20000,
  },
})
