import { defineConfig } from 'vitest/config'

// Test UI chỉ cho logic thuần (không DOM, không WebGL) — chạy trong `make test`.
export default defineConfig({
  test: {
    environment: 'node',
    include: ['src/**/*.test.ts'],
  },
})
