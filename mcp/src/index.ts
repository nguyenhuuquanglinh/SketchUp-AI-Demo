// Điểm vào: Claude Desktop / Claude Code khởi chạy `node mcp/src/index.ts`, nói chuyện qua stdin/stdout.
// stdout dành cho giao thức MCP: mọi thông báo khác ghi ra stderr.
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js'
import { apiBaseUrl, ConfigError } from './config.ts'
import { HttpApi } from './http.ts'
import { createServer } from './server.ts'

let baseUrl: string
try {
  baseUrl = apiBaseUrl(process.env)
} catch (error) {
  if (!(error instanceof ConfigError)) throw error
  process.stderr.write(`ai-furniture MCP: ${error.message}\n`)
  process.exit(1)
}

await createServer(new HttpApi(baseUrl)).connect(new StdioServerTransport())
process.stderr.write(`ai-furniture MCP: sẵn sàng, API ${baseUrl}\n`)
