import { useState } from 'react'

export interface ChatMessage {
  role: 'user' | 'assistant' | 'error'
  text: string
}

interface Props {
  messages: ChatMessage[]
  busy: boolean
  onSend: (prompt: string) => void
}

const EXAMPLES = [
  'Tủ quần áo 3 cánh rộng 1m5 cao 2m2, gỗ sồi, khoang giữa có 2 hộc kéo',
  'Tủ bếp dưới 1m2, bên trái 3 hộc kéo, bên phải 2 cánh',
  'Giường đôi 1m6 x 2m, đầu giường cao 1m1, màu óc chó',
  'Kệ sách 5 tầng rộng 80 phân',
]

export function ChatPanel({ messages, busy, onSend }: Props) {
  const [text, setText] = useState('')

  const submit = () => {
    const prompt = text.trim()
    if (!prompt || busy) return
    onSend(prompt)
    setText('')
  }

  return (
    <section className="card">
      <h2>Mô tả bằng lời</h2>
      <div className="chat-log">
        {messages.length === 0 && (
          <div className="examples">
            {EXAMPLES.map((ex) => (
              <button key={ex} className="chip" onClick={() => setText(ex)}>
                {ex}
              </button>
            ))}
          </div>
        )}
        {messages.map((m, i) => (
          <div key={i} className={`msg msg-${m.role}`}>
            {m.text}
          </div>
        ))}
        {busy && <div className="msg msg-assistant">Đang thiết kế…</div>}
      </div>
      <textarea
        value={text}
        rows={3}
        placeholder="Ví dụ: tủ áo 2 cánh 1m2, 3 đợt, màu trắng. Gửi tiếp để chỉnh sửa: 'thêm 1 hộc kéo'"
        onChange={(e) => setText(e.target.value)}
        onKeyDown={(e) => {
          if (e.key === 'Enter' && (e.metaKey || e.ctrlKey)) submit()
        }}
      />
      <button className="primary" disabled={busy || !text.trim()} onClick={submit}>
        Gửi cho AI (⌘/Ctrl + Enter)
      </button>
    </section>
  )
}
