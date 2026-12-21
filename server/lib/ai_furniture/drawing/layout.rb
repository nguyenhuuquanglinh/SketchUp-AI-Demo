# frozen_string_literal: true

module AIFurniture
  module Drawing
    # Đặt 3 hình chiếu lên tờ giấy (mm giấy, gốc ở góc dưới trái) và chọn tỉ lệ.
    #
    #   ┌──────────────────────────────────────────┐
    #   │  [bằng]                                  │
    #   │  [đứng]        [cạnh phải]               │
    #   │                           ┌ khung tên ┐  │
    #   └──────────────────────────────────────────┘
    # Góc chiếu thứ ba: hình bằng trên hình đứng (cùng x), hình cạnh bên phải hình đứng (cùng sàn).
    module Layout
      PAPER_SIZES = { 'a3' => [420, 297], 'a4' => [297, 210] }.freeze
      SCALES = [1, 2, 5, 10, 15, 20, 25, 30, 40, 50, 75, 100].freeze
      MARGIN = 10
      TITLE_H = 32   # dải khung tên ở đáy tờ
      TITLE_GAP = 4
      DIM_OFFSET = 6 # khoảng từ hình tới bậc kích thước đầu tiên
      DIM_STEP = 7   # khoảng giữa hai bậc
      DIM_TEXT = 3   # chỗ cho chữ số ở bậc ngoài cùng
      LABEL_H = 7    # tên hình chiếu, dưới hình
      GAP = 10       # khe giữa hai hình
      EPS = 1e-6

      TITLE_SIZE = 9 # cỡ chữ (đậm) tên hình chiếu
      TITLE_BASE = 1.5 # đường chân chữ tên hình chiếu, tính từ đáy dải LABEL_H

      # ox, oy: vị trí trên giấy của điểm (min_u, min_v) của hình; box: [x0, y0, x1, y1] gồm hình, kích thước,
      # chữ số và tên hình chiếu; labels: [Label] đã dời sang toạ độ giấy; title_box / title_at: ô và điểm
      # đặt chữ của tên hình chiếu.
      ViewPlacement = Struct.new(:view, :scale, :ox, :oy, :box, :labels, :title_box, :title_at,
                                 keyword_init: true) do
        def to_paper(u, v)
          [ox + (u - view.min_u) / scale.to_f, oy + (v - view.min_v) / scale.to_f]
        end

        def length(mm)
          mm / scale.to_f
        end
      end

      Placement = Struct.new(:scale, :paper, :paper_size, :area, :views, :fits, :views_input, :dims_input,
                             keyword_init: true)

      module_function

      # Tỉ lệ lớn nhất (mẫu số nhỏ nhất) trong SCALES mà mọi thứ vừa khung vẽ; không vừa thì 1:100.
      def fit(views, dims, paper:)
        SCALES.each do |scale|
          placement = measure(views, dims, scale, paper)
          return placement if placement.fits
        end
        measure(views, dims, SCALES.last, paper)
      end

      # Chỗ cần cho kích thước ngoài ở một cạnh của hình (mm giấy).
      def margin(dims, side)
        levels = dims.reject(&:inside?).select { |d| d.side == side }.map(&:level)
        levels.empty? ? 0 : DIM_OFFSET + levels.max * DIM_STEP + DIM_TEXT
      end

      def drawing_area(paper)
        width, height = PAPER_SIZES.fetch(paper)
        [MARGIN, MARGIN + TITLE_H + TITLE_GAP, width - MARGIN, height - MARGIN]
      end

      # Mỗi hình chiếu được đo trong hệ toạ độ riêng (gốc tại góc dưới trái của hình, mm giấy): khung gồm
      # kích thước (ít nhất bằng lề cũ theo margin), mọi ô chữ số, và tên hình chiếu bên dưới — tên dài hơn
      # hình (tủ hẹp) làm rộng khung để không đè tên / hình bên cạnh.
      def measure(views, dims, scale, paper) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
        area = drawing_area(paper)
        front, side, top = views.values_at(:front, :side, :top)
        s = scale.to_f
        local = views.to_h { |key, view| [key, local_frame(view, dims[key] || [], s)] }
        f = local[:front][:box]
        t = local[:top][:box]
        sd = local[:side][:box]
        fh = front.height / s

        # Toạ độ tương đối so với góc hình chiếu đứng.
        tx = (top.min_u - front.min_u) / s
        ty = [f[3], fh + margin(dims[:front] || [], :top)].max + GAP - t[1]
        col1_min = [f[0], tx + t[0]].min
        col1_max = [f[2], tx + t[2]].max
        sx = col1_max + GAP - sd[0]
        sy = (side.min_v - front.min_v) / s
        total_w = sx + sd[2] - col1_min
        bottom = [f[1], sy + sd[1]].min
        total_h = [ty + t[3], sy + sd[3]].max - bottom

        area_w = area[2] - area[0]
        area_h = area[3] - area[1]
        fx = area[0] + (area_w - total_w) / 2.0 - col1_min
        fy = area[1] + (area_h - total_h) / 2.0 - bottom

        placed = {
          front: place(front, scale, fx, fy, local[:front]),
          side: place(side, scale, fx + sx, fy + sy, local[:side]),
          top: place(top, scale, fx + tx, fy + ty, local[:top])
        }
        fits = total_w <= area_w + EPS && total_h <= area_h + EPS
        Placement.new(scale: scale, paper: paper, paper_size: PAPER_SIZES.fetch(paper), area: area, views: placed,
                      fits: fits, views_input: views, dims_input: dims)
      end

      # Khung (tương đối) của một hình: hình + kích thước + chữ số, rồi dải tên hình chiếu bên dưới.
      def local_frame(view, dims, scale) # rubocop:disable Metrics/AbcSize
        w = view.width / scale
        h = view.height / scale
        labels = Labels.arrange(view, dims, scale)
        frame = [-margin(dims, :left), -margin(dims, :bottom), w + margin(dims, :right), h + margin(dims, :top)]
        labels.each do |label|
          e = label.extent
          frame = [[frame[0], e[0]].min, [frame[1], e[1]].min, [frame[2], e[2]].max, [frame[3], e[3]].max]
        end
        title_w = TextMetrics.width(view.title, size: TITLE_SIZE, bold: true)
        asc, desc = TextMetrics.extents(size: TITLE_SIZE, bold: true)
        base = frame[1] - LABEL_H + TITLE_BASE
        title_at = [w / 2.0 - title_w / 2.0, base]
        title_box = [title_at[0], base - desc, title_at[0] + title_w, base + asc]
        box = [[frame[0], title_box[0]].min, frame[1] - LABEL_H, [frame[2], title_box[2]].max, frame[3]]
        { box: box, labels: labels, title_box: title_box, title_at: title_at }
      end

      def place(view, scale, ox, oy, frame)
        move = ->(b) { [b[0] + ox, b[1] + oy, b[2] + ox, b[3] + oy] }
        ViewPlacement.new(view: view, scale: scale, ox: ox, oy: oy, box: move.call(frame[:box]),
                          labels: frame[:labels].map { |l| l.translate(ox, oy) },
                          title_box: move.call(frame[:title_box]),
                          title_at: [frame[:title_at][0] + ox, frame[:title_at][1] + oy])
      end
    end
  end
end
