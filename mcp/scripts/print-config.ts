// `make mcp-config`: in đoạn cấu hình cho Claude Desktop và lệnh `claude mcp add`, dùng đúng đường dẫn tuyệt đối
// của node đang chạy và của mcp/src/index.ts. Chỉ in ra màn hình, không sửa file cấu hình nào.
import { existsSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { apiBaseUrl } from '../src/config.ts'

const entry = fileURLToPath(new URL('../src/index.ts', import.meta.url))
const node = process.execPath
const api = apiBaseUrl(process.env)
const [major = 0, minor = 0] = process.versions.node.split('.').map(Number)

if (major < 22 || (major === 22 && minor < 18)) {
  console.log(`Cảnh báo: Node ${process.version} < 22.18 — MCP server sẽ không chạy. Cài Node mới hơn (vd nvm install 24).`)
}
if (!existsSync(fileURLToPath(new URL('../node_modules/@modelcontextprotocol/sdk', import.meta.url)))) {
  console.log('Cảnh báo: chưa cài phụ thuộc — chạy `make mcp-install`.')
}

const desktop = { mcpServers: { 'ai-furniture': { command: node, args: [entry], env: { AI_FURNITURE_API_URL: api } } } }
const quote = (s: string) => `'${s.replaceAll("'", "'\\''")}'`

console.log(`
Claude Desktop — gộp vào ~/Library/Application Support/Claude/claude_desktop_config.json
(Settings → Developer → Edit Config), rồi thoát hẳn và mở lại Claude Desktop:

${JSON.stringify(desktop, null, 2)}

Claude Code:

  claude mcp add --transport stdio --scope user --env AI_FURNITURE_API_URL=${api} ai-furniture -- ${quote(node)} ${quote(entry)}
`)
