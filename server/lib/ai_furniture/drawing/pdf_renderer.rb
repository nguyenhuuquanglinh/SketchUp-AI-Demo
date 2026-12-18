# frozen_string_literal: true

require 'date'
require 'prawn'
require 'prawn/table'

module AIFurniture
  module Drawing
    # Bản vẽ 2D → PDF (Prawn). Font DejaVu Sans Condensed nhúng để hiện tiếng Việt có dấu.
    #   Trang 1: 3 hình chiếu + kích thước (Geometry / Dimensions / Layout) + khung tên.
    #   Trang 2+: bảng cắt, tổng hợp vật liệu, mặt bàn, gỗ thanh, phụ kiện, ghi chú.
    module PdfRenderer
      FONT = 'DejaVuSansCondensed'
      FONT_DIR = File.expand_path('../../../assets/fonts', __dir__)
      PAPERS = { 'a3' => 'A3', 'a4' => 'A4' }.freeze

      module_function

      # Tài liệu Prawn rỗng, khổ ngang, lề 0 (bản vẽ tự đặt lề theo mm), đã đăng ký font.
      def document(paper:)
        doc = Prawn::Document.new(page_size: PAPERS.fetch(paper), page_layout: :landscape, margin: 0,
                                  info: { Creator: 'AI Furniture', Producer: 'AI Furniture' })
        doc.font_families.update(
          FONT => { normal: File.join(FONT_DIR, "#{FONT}.ttf"), bold: File.join(FONT_DIR, "#{FONT}-Bold.ttf") }
        )
        doc.font(FONT)
        doc
      end

      # spec: spec đã chuẩn hoá (FurnitureFactory); panels: [Core::Panel]; cut_list / hardware: kết quả lõi.
      def render(spec:, panels:, cut_list:, hardware:, workshop_name:, paper: 'a3', date: Date.today)
        Sheet.new(spec: spec, panels: panels, cut_list: cut_list, hardware: hardware,
                  workshop_name: workshop_name, paper: paper, date: date).render
      end

      # Một lần vẽ. Toạ độ bản vẽ tính bằng mm giấy (gốc dưới trái), đổi sang point khi gọi Prawn.
      class Sheet # rubocop:disable Metrics/ClassLength
        MM = 72.0 / 25.4
        LINE = '444444'
        DIM_COLOR = '1F4E79'
        FILLS = { 'back' => 'D6CCBB', 'countertop' => 'BDBDBD', 'mattress' => 'FFFFFF' }.freeze
        DEFAULT_FILL = 'E9DFCF'
        FRONT_ROLES = %w[door drawer_front].freeze
        DIM_SIZE = 7
        MIN_DIM_SIZE = 4.5
        TICK = 1.2 # nửa vạch chéo ở đầu đường kích thước (mm)
        TITLE_W = { 'a3' => 190, 'a4' => 160 }.freeze
        TABLE_MARGIN = 12

        def initialize(spec:, panels:, cut_list:, hardware:, workshop_name:, paper:, date:)
          @spec = spec
          @panels = panels
          @cut_list = cut_list
          @hardware = hardware
          @workshop_name = workshop_name.to_s.strip
          @paper = paper
          @date = date
          views = Geometry.views(panels)
          @dims = Dimensions.for(views, panels)
          @placement = Layout.fit(views, @dims, paper: paper)
          @doc = PdfRenderer.document(paper: paper)
        end

        def render
          draw_frame
          @placement.views.each { |key, placed| draw_view(placed, @dims[key]) }
          draw_title_block
          draw_tables
          number_pages
          @doc.render
        end

        private

        def pt(mm)
          mm * MM
        end

        def title
          name = @spec['name'].to_s.strip
          name.empty? ? AICabinet::Core::Catalog.label(@spec['type']) : name
        end

        def material_text
          mat = @spec['material'] || {}
          "#{mat['name']} #{num(mat['thickness'])} mm".strip
        end

        # Số kiểu Việt: phần thập phân dùng dấu phẩy, bỏ ",0".
        def num(value)
          return value.to_s unless value.is_a?(Numeric)

          r = value.to_f.round(2)
          r == r.to_i ? r.to_i.to_s : r.to_s.sub('.', ',')
        end

        # --- Trang 1 -------------------------------------------------------------------------------

        def draw_frame
          w, h = @placement.paper_size
          m = Layout::MARGIN
          @doc.line_width = 0.8
          @doc.stroke_color LINE
          @doc.stroke_rectangle [pt(m), pt(h - m)], pt(w - 2 * m), pt(h - 2 * m)
        end

        def draw_view(placed, dims)
          @doc.line_width = 0.4
          placed.view.rects.each { |rect| draw_rect(placed, rect) }
          dims.each { |dim| draw_dim(placed, dim) }
          draw_view_title(placed)
        end

        def draw_rect(placed, rect)
          x, y = placed.to_paper(rect.u, rect.v)
          corner = [pt(x), pt(y + placed.length(rect.h))]
          w = pt(placed.length(rect.w))
          h = pt(placed.length(rect.h))
          @doc.stroke_color LINE
          if FRONT_ROLES.include?(rect.role)
            @doc.dash(2, space: 1.5)
            @doc.stroke_rectangle corner, w, h
            @doc.undash
          else
            @doc.fill_color FILLS.fetch(rect.role, DEFAULT_FILL)
            @doc.fill_and_stroke_rectangle corner, w, h
          end
        end

        def draw_view_title(placed)
          view = placed.view
          cx = placed.to_paper((view.min_u + view.max_u) / 2.0, view.min_v)[0]
          y = placed.box[1] + 1.5
          @doc.fill_color '000000'
          @doc.font(FONT, style: :bold) do
            text = view.title
            width = @doc.width_of(text, size: 9)
            @doc.draw_text text, at: [pt(cx) - width / 2, pt(y)], size: 9
          end
        end

        # Đường kích thước: hai đường dóng (với kích thước ngoài), đường đo, vạch chéo hai đầu, chữ số.
        def draw_dim(placed, dim)
          view = placed.view
          @doc.stroke_color DIM_COLOR
          @doc.fill_color DIM_COLOR
          @doc.line_width = 0.3
          if dim.axis == :h
            x1 = placed.to_paper(dim.a, 0)[0]
            x2 = placed.to_paper(dim.b, 0)[0]
            y, edge = h_line_position(placed, view, dim)
            if edge
              line(x1, edge, x1, y + (y > edge ? 1.5 : -1.5))
              line(x2, edge, x2, y + (y > edge ? 1.5 : -1.5))
            end
            line(x1, y, x2, y)
            tick(x1, y)
            tick(x2, y)
            draw_h_text(dim.text, (x1 + x2) / 2.0, y + 0.8, x2 - x1)
          else
            y1 = placed.to_paper(0, dim.a)[1]
            y2 = placed.to_paper(0, dim.b)[1]
            x, edge = v_line_position(placed, view, dim)
            if edge
              line(edge, y1, x + (x > edge ? 1.5 : -1.5), y1)
              line(edge, y2, x + (x > edge ? 1.5 : -1.5), y2)
            end
            line(x, y1, x, y2)
            tick(x, y1)
            tick(x, y2)
            draw_v_text(dim.text, x - 0.8, (y1 + y2) / 2.0, y2 - y1, boxed: dim.inside?)
          end
        end

        # Vị trí đường đo ngang và mép hình để kéo đường dóng (nil với kích thước trong hình).
        def h_line_position(placed, view, dim)
          return [placed.to_paper(0, dim.at)[1], nil] if dim.inside?

          offset = Layout::DIM_OFFSET + dim.level * Layout::DIM_STEP
          if dim.side == :top
            edge = placed.to_paper(0, view.max_v)[1]
            [edge + offset, edge + 0.8]
          else
            edge = placed.to_paper(0, view.min_v)[1]
            [edge - offset, edge - 0.8]
          end
        end

        def v_line_position(placed, view, dim)
          return [placed.to_paper(dim.at, 0)[0], nil] if dim.inside?

          offset = Layout::DIM_OFFSET + dim.level * Layout::DIM_STEP
          if dim.side == :right
            edge = placed.to_paper(view.max_u, 0)[0]
            [edge + offset, edge + 0.8]
          else
            edge = placed.to_paper(view.min_u, 0)[0]
            [edge - offset, edge - 0.8]
          end
        end

        def line(x1, y1, x2, y2)
          @doc.stroke_line [pt(x1), pt(y1)], [pt(x2), pt(y2)]
        end

        def tick(x, y)
          line(x - TICK, y - TICK, x + TICK, y + TICK)
        end

        # Cỡ chữ lớn nhất (≤ DIM_SIZE, ≥ MIN_DIM_SIZE) để chữ không dài hơn đường đo.
        def dim_size(text, length_mm)
          size = DIM_SIZE.to_f
          size -= 0.5 while size > MIN_DIM_SIZE && @doc.width_of(text, size: size) > pt(length_mm) - 2
          size
        end

        def draw_h_text(text, cx, y, length_mm)
          size = dim_size(text, length_mm)
          width = @doc.width_of(text, size: size)
          @doc.draw_text text, at: [pt(cx) - width / 2, pt(y)], size: size
        end

        # Chữ đứng (xoay 90°) nằm bên trái đường đo; trong hình thì có nền trắng để đọc được trên tấm.
        def draw_v_text(text, x, cy, length_mm, boxed: false)
          size = dim_size(text, length_mm)
          width = @doc.width_of(text, size: size)
          if boxed
            @doc.fill_color 'FFFFFF'
            @doc.fill_rectangle [pt(x) - size, pt(cy) + width / 2 + 1], size + 1, width + 2
            @doc.fill_color DIM_COLOR
          end
          @doc.draw_text text, at: [pt(x), pt(cy) - width / 2], size: size, rotate: 90
        end

        def draw_title_block
          w, = @placement.paper_size
          m = Layout::MARGIN
          bw = TITLE_W.fetch(@paper)
          bh = Layout::TITLE_H
          x0 = w - m - bw
          y0 = m
          @doc.stroke_color LINE
          @doc.fill_color '000000'
          @doc.line_width = 0.6
          @doc.stroke_rectangle [pt(x0), pt(y0 + bh)], pt(bw), pt(bh)
          row = bh / 4.0
          (1..3).each { |i| line(x0, y0 + i * row, x0 + bw, y0 + i * row) }
          half = x0 + bw / 2.0
          line(half, y0, half, y0 + 3 * row)

          @doc.font(FONT, style: :bold) { cell(title, x0, y0 + 3 * row, bw, row, size: 11) }
          cell("Loại: #{AICabinet::Core::Catalog.label(@spec['type'])}", x0, y0 + 2 * row, bw / 2.0, row)
          cell("Xưởng: #{@workshop_name.empty? ? '—' : @workshop_name}", half, y0 + 2 * row, bw / 2.0, row)
          cell("Vật liệu: #{material_text}", x0, y0 + row, bw / 2.0, row)
          cell("Ngày: #{@date.strftime('%d/%m/%Y')}", half, y0 + row, bw / 2.0, row)
          cell("Tỉ lệ 1:#{@placement.scale}  ·  Khổ #{PAPERS.fetch(@paper)}  ·  Đơn vị: mm", x0, y0, bw / 2.0, row)
          @page_cell = [half, y0, bw / 2.0, row]

          note = 'Kích thước tính bằng mm. Cánh / mặt hộc vẽ nét đứt. Góc chiếu thứ ba: ' \
                 'hình chiếu bằng ở trên, hình chiếu cạnh ở bên phải hình chiếu đứng.'
          @doc.text_box note, at: [pt(m + 3), pt(y0 + bh - 2)], width: pt(x0 - m - 8), height: pt(bh - 4),
                              size: 7, color: '555555'
        end

        def cell(text, x, y, width, height, size: 8)
          @doc.text_box text, at: [pt(x + 2), pt(y + height) - 2], width: pt(width - 4), height: pt(height) - 2,
                              size: size, valign: :center, overflow: :shrink_to_fit, min_font_size: 5
        end

        # --- Trang 2+ ------------------------------------------------------------------------------

        def draw_tables
          @doc.start_new_page
          m = pt(TABLE_MARGIN)
          @doc.bounding_box([m, @doc.bounds.top - m], width: @doc.bounds.width - 2 * m,
                                                     height: @doc.bounds.height - 2 * m - pt(6)) do
            @doc.fill_color '000000'
            @doc.font(FONT, style: :bold) { @doc.text "Bảng vật tư – #{title}", size: 14 }
            @doc.text "#{AICabinet::Core::Catalog.label(@spec['type'])} · Vật liệu: #{material_text} · " \
                      "Xưởng: #{@workshop_name.empty? ? '—' : @workshop_name}", size: 9, color: '555555'
            cut_table
            summary_table
            countertop_table
            solid_wood_table
            hardware_table
            notes
          end
        end

        def heading(text)
          @doc.move_down 10
          @doc.font(FONT, style: :bold) { @doc.text text, size: 11 }
          @doc.move_down 4
        end

        def table(header, rows, numeric: [])
          data = [header] + rows.map { |r| r.map { |v| num(v) } }
          @doc.table(data, header: true, width: @doc.bounds.width,
                           cell_style: { size: 8, padding: [2, 4], border_color: 'AAAAAA' }) do |t|
            t.row(0).font_style = :bold
            t.row(0).background_color = 'EEEEEE'
            numeric.each { |i| t.column(i).rows(1..(data.size - 1)).align = :right }
          end
        end

        def cut_table
          heading('Bảng cắt ván')
          rows = Services::CutListExport.cut_rows(@cut_list)
          return @doc.text('Không có tấm nào cần cắt.', size: 9) if rows.empty?

          rows = rows.map { |r| r.each_with_index.map { |v, i| i == 8 ? format('%.2f', v).sub('.', ',') : v } }
          table(Services::CutListExport::CUT_HEADER, rows, numeric: [0, 3, 4, 5, 6, 8])
        end

        def summary_table
          summary = @cut_list[:summary]
          return if summary.empty?

          heading('Tổng hợp vật liệu')
          rows = summary.map { |s| [s[:material], s[:thickness], s[:area_m2], s[:edge_banding_m]] }
          rows << ['Tổng', '', summary.sum { |s| s[:area_m2].to_f }.round(2),
                   summary.sum { |s| s[:edge_banding_m].to_f }.round(2)]
          table(Services::CutListExport::SUMMARY_HEADER, rows, numeric: [1, 2, 3])
        end

        def countertop_table
          return if @cut_list[:countertop].empty?

          heading('Mặt bàn')
          rows = @cut_list[:countertop].map { |c| [c[:name], c[:length], c[:depth], c[:thickness], c[:quantity]] }
          table(Services::CutListExport::COUNTERTOP_HEADER, rows, numeric: [1, 2, 3, 4])
        end

        def solid_wood_table
          return if @cut_list[:solid_wood].empty?

          heading('Gỗ thanh')
          rows = @cut_list[:solid_wood].map { |w| [w[:name], w[:length], w[:section], w[:quantity]] }
          table(Services::CutListExport::SOLID_WOOD_HEADER, rows, numeric: [1, 3])
        end

        def hardware_table
          return if @hardware.empty?

          heading('Phụ kiện')
          rows = @hardware.map { |h| [h[:name], h[:detail], h[:unit], h[:quantity]] }
          table(Services::CutListExport::HARDWARE_HEADER, rows, numeric: [3])
        end

        def notes
          list = Array(@spec['notes']).map(&:to_s).reject(&:empty?)
          return if list.empty?

          heading('Ghi chú')
          list.each { |n| @doc.text "• #{n}", size: 9 }
        end

        def number_pages
          x, y, w, h = @page_cell
          @doc.fill_color '000000'
          @doc.number_pages 'Trang <page>/<total>', page_filter: [1], at: [pt(x + 2), pt(y + h) - 2],
                                                     width: pt(w - 4), height: pt(h) - 2, size: 8, valign: :center
          @doc.number_pages "#{title} – Trang <page>/<total>", page_filter: ->(p) { p > 1 }, start_count_at: 2,
                                                                 at: [pt(TABLE_MARGIN), pt(TABLE_MARGIN)],
                                                                 width: @doc.bounds.width - 2 * pt(TABLE_MARGIN),
                                                                 align: :right, size: 8, color: '555555'
        end
      end
    end
  end
end
