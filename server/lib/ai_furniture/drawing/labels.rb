# frozen_string_literal: true

module AIFurniture
  module Drawing
    # Hình học một đường kích thước đã xếp chỗ (mm giấy, gốc tại góc (min_u, min_v) của hình — Layout
    # dời sang toạ độ trên tờ giấy):
    #   line       : [x1, y1, x2, y2] đường đo
    #   extensions : [[x1, y1, x2, y2], ...] hai đường dóng (rỗng với kích thước trong hình)
    #   box        : [x0, y0, x1, y1] ô chữ số; anchor + rotate: tham số draw_text
    #   row        : 0 = sát đường đo, 1 = hàng so le thứ hai
    #   outside    : chữ đặt ra ngoài đầu đường đo (nối dài đường đo làm đường dẫn)
    #   leader     : [x1, y1, x2, y2] đường dẫn từ đường đo tới chữ đã dời chỗ, nil nếu chữ ở chỗ thường
    #   boxed      : có nền trắng (chữ nằm trên hình)
    Label = Struct.new(:dim, :line, :extensions, :box, :anchor, :rotate, :row, :outside, :leader, :boxed,
                       keyword_init: true) do
      def translate(dx, dy)
        move = ->(seg) { seg && [seg[0] + dx, seg[1] + dy, seg[2] + dx, seg[3] + dy] }
        Label.new(dim: dim, line: move.call(line), extensions: extensions.map(&move), box: move.call(box),
                  anchor: [anchor[0] + dx, anchor[1] + dy], rotate: rotate, row: row, outside: outside,
                  leader: move.call(leader), boxed: boxed)
      end

      # Khung bao mọi nét + chữ của kích thước này.
      def extent
        segs = [line, box, leader].compact + extensions
        xs = segs.flat_map { |s| [s[0], s[2]] }
        ys = segs.flat_map { |s| [s[1], s[3]] }
        t = Labels::TICK
        [[xs.min, line[0] - t, line[2] - t].min, [ys.min, line[1] - t, line[3] - t].min,
         [xs.max, line[0] + t, line[2] + t].max, [ys.max, line[1] + t, line[3] + t].max]
      end
    end

    # Xếp chữ số kích thước của một hình chiếu để không ô chữ nào chồng lên nhau, luôn ở cỡ SIZE
    # (không thu nhỏ):
    #   1. vừa giữa hai đường dóng và chỗ còn trống → giữa đường đo, hàng sát đường (như cũ);
    #   2. kích thước đứng một mình trên đường của nó → đưa chữ ra ngoài đầu đường đo, nối dài đường đo;
    #   3. còn lại (chuỗi kích thước liền nhau, vd. khoang hẹp) → xếp so le hai hàng (hàng thứ hai có
    #      đường dẫn); vẫn vướng thì trượt dọc đường đo tới chỗ trống gần nhất, kèm đường dẫn.
    module Labels
      SIZE = 7
      DIM_OFFSET = 6 # khoảng từ hình tới bậc kích thước đầu tiên (mm giấy)
      DIM_STEP = 7   # khoảng giữa hai bậc
      TEXT_GAP = 0.8 # đường đo → đường chân chữ
      ROW_GAP = 0.5  # giữa hai hàng chữ
      PAD = 1.0      # chữ cách đường dóng (và vạch chéo) tối thiểu
      SPACING = 0.4  # hai ô chữ cách nhau tối thiểu
      SLIDE_STEP = 0.5
      MAX_SLIDE = 400
      TICK = 1.2

      module_function

      # view: Geometry::View; dims: [Dim]; scale: mẫu số tỉ lệ → [Label] theo thứ tự dims.
      def arrange(view, dims, scale)
        asc, desc = TextMetrics.extents(size: SIZE)
        geo = dims.map { |dim| geometry(view, dim, scale.to_f) }
        groups = geo.group_by { |g| g[:group] }
        placed = []
        labels = Array.new(dims.size)
        # Lượt 1: chữ vừa chỗ thường giữ nguyên chỗ đó.
        geo.each_with_index do |g, i|
          label = centered(g, 0, asc, desc)
          next unless fits?(g) && free?(label.box, placed)

          labels[i] = label
          placed << label.box
        end
        # Lượt 2: chữ còn lại, kích thước trong cùng (bậc thấp) trước.
        order = geo.each_index.reject { |i| labels[i] }.sort_by { |i| [geo[i][:level], geo[i][:center]] }
        order.each do |i|
          labels[i] = relocate(geo[i], groups[geo[i][:group]].size == 1, placed, asc, desc)
          placed << labels[i].box
        end
        labels
      end

      # Đường đo, đường dóng và thông số dọc (along) / ngang (perp) đường đo của một kích thước.
      def geometry(view, dim, scale) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
        w = view.width / scale
        h = view.height / scale
        offset = DIM_OFFSET + dim.level.to_i * DIM_STEP
        if dim.axis == :h
          a = (dim.a - view.min_u) / scale
          b = (dim.b - view.min_u) / scale
          if dim.inside?
            pos = (dim.at - view.min_v) / scale
            ext = []
          elsif dim.side == :top
            pos = h + offset
            ext = [[a, h + 0.8, a, pos + 1.5], [b, h + 0.8, b, pos + 1.5]]
          else
            pos = -offset
            ext = [[a, -0.8, a, pos - 1.5], [b, -0.8, b, pos - 1.5]]
          end
          line = [a, pos, b, pos]
        else
          a = (dim.a - view.min_v) / scale
          b = (dim.b - view.min_v) / scale
          if dim.inside?
            pos = (dim.at - view.min_u) / scale
            ext = []
          elsif dim.side == :right
            pos = w + offset
            ext = [[w + 0.8, a, pos + 1.5, a], [w + 0.8, b, pos + 1.5, b]]
          else
            pos = -offset
            ext = [[-0.8, a, pos - 1.5, a], [-0.8, b, pos - 1.5, b]]
          end
          line = [pos, a, pos, b]
        end
        { dim: dim, axis: dim.axis, a: a, b: b, center: (a + b) / 2.0, pos: pos, line: line, extensions: ext,
          length: TextMetrics.width(dim.text, size: SIZE),
          # Hàng thứ hai đi ra xa hình (dưới / phải) hoặc xa thêm về phía chữ (trên / trái / trong hình).
          away: %i[bottom right].include?(dim.side),
          level: dim.inside? ? -1 : dim.level.to_i,
          group: dim.inside? ? [:inside, dim.axis, dim.at.round(3)] : [:outside, dim.axis, dim.side, dim.level] }
      end

      def fits?(geo)
        geo[:length] <= geo[:b] - geo[:a] - 2 * PAD
      end

      def free?(box, placed)
        placed.none? do |o|
          box[0] < o[2] + SPACING && o[0] < box[2] + SPACING && box[1] < o[3] + SPACING && o[1] < box[3] + SPACING
        end
      end

      # Vị trí đường chân chữ (ngang: y; đứng: x) của hàng row.
      def baseline(geo, row, asc, desc)
        pos = geo[:pos]
        if geo[:axis] == :h
          return pos + TEXT_GAP if row.zero?

          geo[:away] ? pos - TEXT_GAP - asc : pos + TEXT_GAP + asc + ROW_GAP + desc
        else
          return pos - TEXT_GAP if row.zero?

          geo[:away] ? pos + TEXT_GAP + asc : pos - TEXT_GAP - asc - ROW_GAP - desc
        end
      end

      # Ô chữ bắt đầu tại start (dọc đường đo) trên hàng row.
      def build(geo, row, start, asc, desc, outside: false, leader: nil)
        base = baseline(geo, row, asc, desc)
        len = geo[:length]
        if geo[:axis] == :h
          box = [start, base - desc, start + len, base + asc]
          anchor = [start, base]
          rotate = 0
        else
          # Chữ xoay 90°: chân chữ chạy lên, phần trên chữ quay sang trái.
          box = [base - asc, start, base + desc, start + len]
          anchor = [base, start]
          rotate = 90
        end
        Label.new(dim: geo[:dim], line: geo[:line], extensions: geo[:extensions], box: box, anchor: anchor,
                  rotate: rotate, row: row, outside: outside, leader: leader, boxed: geo[:dim].inside?)
      end

      def centered(geo, row, asc, desc)
        build(geo, row, geo[:center] - geo[:length] / 2.0, asc, desc)
      end

      def relocate(geo, alone, placed, asc, desc)
        candidates(geo, alone, asc, desc).each { |label| return label if free?(label.box, placed) }
        centered(geo, 1, asc, desc).tap { |l| l.leader = leader_to(geo, l) }
      end

      # Ứng viên theo thứ tự ưu tiên (lazy để dừng ở chỗ trống đầu tiên).
      def candidates(geo, alone, asc, desc)
        Enumerator.new do |out|
          if alone
            after = geo[:b] + PAD
            out << build(geo, 0, after, asc, desc, outside: true, leader: along(geo, geo[:b], after + geo[:length]))
            before = geo[:a] - PAD - geo[:length]
            out << build(geo, 0, before, asc, desc, outside: true, leader: along(geo, before, geo[:a]))
          end
          # Xếp so le: hàng thứ hai (có đường dẫn) rồi hàng sát đường, cùng giữa đường đo; còn vướng thì
          # trượt dọc đường đo, xen kẽ hai hàng, ra xa dần.
          base = geo[:center] - geo[:length] / 2.0
          (0..MAX_SLIDE).each do |k|
            shifts = k.zero? ? [0] : [k * SLIDE_STEP, -k * SLIDE_STEP]
            shifts.each do |shift|
              [1, 0].each do |row|
                label = build(geo, row, base + shift, asc, desc)
                label.leader = leader_to(geo, label) if row == 1 || shift != 0
                out << label
              end
            end
          end
        end
      end

      # Đoạn nối dài đường đo từ p tới q (dọc đường đo).
      def along(geo, p, q)
        geo[:axis] == :h ? [p, geo[:pos], q, geo[:pos]] : [geo[:pos], p, geo[:pos], q]
      end

      # Đường dẫn từ giữa đường đo tới cạnh gần của ô chữ ở hàng thứ hai.
      def leader_to(geo, label)
        box = label.box
        away = geo[:away] && label.row == 1
        if geo[:axis] == :h
          y = away ? box[3] : box[1]
          [geo[:center], geo[:pos], (box[0] + box[2]) / 2.0, y]
        else
          x = away ? box[0] : box[2]
          [geo[:pos], geo[:center], x, (box[1] + box[3]) / 2.0]
        end
      end
    end
  end
end
