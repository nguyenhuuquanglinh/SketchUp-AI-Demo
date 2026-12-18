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

      # ox, oy: vị trí trên giấy của điểm (min_u, min_v) của hình; box: [x0, y0, x1, y1] gồm kích thước + tên.
      ViewPlacement = Struct.new(:view, :scale, :ox, :oy, :box, keyword_init: true) do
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

      def measure(views, dims, scale, paper) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
        area = drawing_area(paper)
        front, side, top = views.values_at(:front, :side, :top)
        m = ->(key, edge) { margin(dims[key] || [], edge) }
        s = scale.to_f
        fw = front.width / s
        fh = front.height / s
        sw = side.width / s
        sh = side.height / s
        tw = top.width / s
        th = top.height / s

        left = [m.call(:front, :left), m.call(:top, :left)].max
        right = [m.call(:front, :right), m.call(:top, :right)].max
        col1 = left + [fw, tw].max + right
        total_w = col1 + GAP + m.call(:side, :left) + sw + m.call(:side, :right)
        bottom = [m.call(:front, :bottom), m.call(:side, :bottom)].max + LABEL_H
        top_stack = m.call(:front, :top) + GAP + m.call(:top, :bottom) + LABEL_H + th + m.call(:top, :top)
        total_h = bottom + fh + [top_stack, sh - fh + m.call(:side, :top)].max

        area_w = area[2] - area[0]
        area_h = area[3] - area[1]
        x0 = area[0] + (area_w - total_w) / 2.0
        y0 = area[1] + (area_h - total_h) / 2.0

        fx = x0 + left
        fy = y0 + bottom
        tx = fx + (top.min_u - front.min_u) / s
        ty = fy + fh + m.call(:front, :top) + GAP + LABEL_H + m.call(:top, :bottom)
        sx = x0 + col1 + GAP + m.call(:side, :left)
        sy = fy + (side.min_v - front.min_v) / s

        placed = {
          front: place(front, scale, fx, fy, fw, fh, dims[:front] || []),
          side: place(side, scale, sx, sy, sw, sh, dims[:side] || []),
          top: place(top, scale, tx, ty, tw, th, dims[:top] || [])
        }
        fits = total_w <= area_w + EPS && total_h <= area_h + EPS
        Placement.new(scale: scale, paper: paper, paper_size: PAPER_SIZES.fetch(paper), area: area, views: placed,
                      fits: fits, views_input: views, dims_input: dims)
      end

      def place(view, scale, ox, oy, width, height, dims)
        box = [ox - margin(dims, :left), oy - margin(dims, :bottom) - LABEL_H,
               ox + width + margin(dims, :right), oy + height + margin(dims, :top)]
        ViewPlacement.new(view: view, scale: scale, ox: ox, oy: oy, box: box)
      end
    end
  end
end
