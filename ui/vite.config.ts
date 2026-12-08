import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'
import { viteSingleFile } from 'vite-plugin-singlefile'

// HtmlDialog của SketchUp nạp UI bằng file:// — Chromium chặn <script type="module">
// từ file://, nên gộp toàn bộ JS/CSS vào MỘT file index.html.
export default defineConfig({
  plugins: [react(), viteSingleFile()],
  base: './',
  build: {
    outDir: '../extension/ai_cabinet/html',
    emptyOutDir: true,
  },
  server: { port: 5173, strictPort: true },
})
