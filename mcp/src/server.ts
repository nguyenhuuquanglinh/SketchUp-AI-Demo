// McpServer với bộ tool của AI Furniture.
import { readFileSync } from 'node:fs'
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js'
import type { Api } from './http.ts'
import { runTool, TOOLS } from './tools.ts'

const pkg = JSON.parse(readFileSync(new URL('../package.json', import.meta.url), 'utf8')) as { version: string }

export const SERVER_NAME = 'ai-furniture'

const INSTRUCTIONS =
  'AI Furniture: thiết kế nội thất bằng FurnitureSpec (JSON) và dựng trong SketchUp. ' +
  'Quy trình gợi ý: list_furniture_types → preview_design (kiểm spec, xem bảng cắt) → build_in_sketchup → capture_view để xem. ' +
  'Kích thước tính bằng mm. Mọi spec được kiểm bởi API; lỗi trả về bằng tiếng Việt. Xoá món chỉ khi người dùng yêu cầu.'

export function createServer(api: Api): McpServer {
  const server = new McpServer({ name: SERVER_NAME, version: pkg.version }, { instructions: INSTRUCTIONS })
  for (const def of TOOLS) {
    server.registerTool(
      def.name,
      { title: def.title, description: def.description, inputSchema: def.inputSchema, annotations: def.annotations },
      (args: unknown) => runTool(def, args, api),
    )
  }
  return server
}
