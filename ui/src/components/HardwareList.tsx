import type { HardwareItem } from '../types'

export function HardwareList({ items }: { items: HardwareItem[] }) {
  return (
    <section className="hardware-list">
      <h3>Phụ kiện</h3>
      {items.length === 0 ? (
        <p className="muted">Không có phụ kiện</p>
      ) : (
        <>
          <table>
            <thead>
              <tr>
                <th>Tên</th>
                <th>Quy cách</th>
                <th>Đơn vị</th>
                <th className="num">Số lượng</th>
              </tr>
            </thead>
            <tbody>
              {items.map((h, i) => (
                <tr key={`${i}-${h.name}`}>
                  <td>{h.name}</td>
                  <td>{h.detail}</td>
                  <td>{h.unit}</td>
                  <td className="num">{h.quantity}</td>
                </tr>
              ))}
            </tbody>
          </table>
          {/* Chú thích chỉ có nghĩa khi bảng có dòng. */}
          <p className="muted">Phụ kiện không nằm trong bảng cắt ván.</p>
        </>
      )}
    </section>
  )
}
