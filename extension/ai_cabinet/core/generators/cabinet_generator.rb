# frozen_string_literal: true

require_relative '../panel'
require_relative '../drawer_slide'

module AICabinet
  module Core
    module Generators
      # Sinh danh sách tấm ván cho các loại tủ dạng thùng:
      # wardrobe, kitchen_base, kitchen_wall, bookshelf.
      #
      # Kiểu ghép (base):
      #   - Hông chạy suốt từ sàn đến nóc; nóc, đáy lọt giữa 2 hông.
      #   - Hậu lọt lòng (inset) ở phía sau.
      #   - Cánh và mặt hộc kéo phủ ngoài (full overlay) phía trước (y < 0).
      #   - Đợt lùi vào 20 mm so với mép trước.
      class CabinetGenerator
        SHELF_SETBACK = 20.0    # đợt lùi so với mép trước (mm)
        PLINTH_SETBACK = 40.0   # len chân lùi so với mép trước (mm)
        MIN_BOX_INNER_HEIGHT = 40.0 # lòng hộp (cao hộp - đáy) tối thiểu để làm hộp (mm)
        COUNTERTOP_THICKNESS = 30.0
        COUNTERTOP_OVERHANG = 20.0

        def self.call(spec)
          new(spec).panels
        end

        def initialize(spec)
          @spec = spec
          @cab = spec['cabinet']
          mat = spec['material']
          @t = mat['thickness'].to_f
          @bt = mat['back_thickness'].to_f
          @dt = mat['door_thickness'].to_f
          @w = @cab['width'].to_f
          @h = @cab['height'].to_f
          @d = @cab['depth'].to_f
          @p = @cab['plinth_height'].to_f
          @gap = spec['production']['door_gap'].to_f # khe hở giữa các cánh (mm)
          @slide_gap = spec['production']['drawer_slide_gap'].to_f
          @slide_length = DrawerSlide.fit(spec)[0].to_f
          @panels = []
        end

        def panels
          build_carcass
          sections_layout.each_with_index { |sec, i| build_section(sec, i + 1) }
          build_dividers
          build_countertop if @cab['countertop']
          @panels
        end

        private

        def add(name, role, x, y, z, sx, sy, sz, material = 'carcass', edges: nil)
          return if sx <= 0 || sy <= 0 || sz <= 0

          @panels << Panel.new(name, role, x, y, z, sx, sy, sz, material, edges)
        end

        # Lòng tủ (phần bên trong thùng)
        def inner_z0
          @p + @t
        end

        def inner_z1
          @h - @t
        end

        def inner_depth
          @d - @bt
        end

        def build_carcass
          add('Hông trái', :side, 0, 0, 0, @t, @d, @h, edges: :front)
          add('Hông phải', :side, @w - @t, 0, 0, @t, @d, @h, edges: :front)
          add('Đáy', :bottom, @t, 0, @p, @w - 2 * @t, @d, @t, edges: :front)
          add('Nóc', :top, @t, 0, @h - @t, @w - 2 * @t, @d, @t, edges: :front)
          add('Hậu', :back, @t, @d - @bt, inner_z0, @w - 2 * @t, @bt, inner_z1 - inner_z0, 'back')
          return unless @p.positive?

          add('Len chân', :plinth, @t, PLINTH_SETBACK, 0, @w - 2 * @t, @t, @p, edges: :front)
        end

        # Trả về [{x:, width:, spec:, left_outer:, right_outer:}] theo thứ tự trái → phải.
        def sections_layout
          @sections_layout ||= begin
            sections = @cab['sections']
            n = sections.size
            usable = @w - 2 * @t - (n - 1) * @t
            ratio_sum = sections.sum { |s| s['width_ratio'].to_f }
            x = @t
            sections.each_with_index.map do |s, i|
              width = usable * s['width_ratio'].to_f / ratio_sum
              sec = { x: x, width: width, spec: s, left_outer: i.zero?, right_outer: i == n - 1 }
              x += width + @t
              sec
            end
          end
        end

        def build_dividers
          sections_layout[0..-2].each_with_index do |sec, i|
            add("Vách #{i + 1}", :divider, sec[:x] + sec[:width], 0, inner_z0,
                @t, inner_depth, inner_z1 - inner_z0, edges: :front)
          end
        end

        def build_section(sec, idx)
          s = sec[:spec]
          tag = "K#{idx}"
          drawers = s['drawers'].to_i
          drawer_h = s['drawer_height'].to_f

          # Vùng mặt trước mà cánh / mặt hộc phủ lên (full overlay):
          # phủ hết độ dày hông ở mép ngoài, phủ nửa vách ở mép trong.
          fx0 = sec[:x] - (sec[:left_outer] ? @t : @t / 2)
          fx1 = sec[:x] + sec[:width] + (sec[:right_outer] ? @t : @t / 2)
          front_z0 = @p
          drawer_zone_top = front_z0 + drawers * drawer_h

          build_drawer_fronts(tag, fx0, fx1, front_z0, drawers, drawer_h)

          # Đợt cố định ngăn vùng hộc kéo với phần phía trên
          shelves_z0 = inner_z0
          fixed_z = nil
          if drawers.positive? && drawer_zone_top < inner_z1 - @t
            fixed_z = [drawer_zone_top - @t / 2, inner_z0].max
            add("Đợt cố định #{tag}", :shelf, sec[:x], 0, fixed_z, sec[:width], inner_depth, @t, edges: :front)
            shelves_z0 = fixed_z + @t
          end

          build_drawer_boxes(tag, sec, front_z0, drawers, drawer_h, fixed_z)

          build_shelves(tag, sec, shelves_z0, s['shelves'].to_i)
          build_doors(tag, fx0, fx1, drawer_zone_top, @h, s['doors'].to_i)
        end

        def build_shelves(tag, sec, z0, count)
          return unless count.positive?

          gap = (inner_z1 - z0 - count * @t) / (count + 1)
          count.times do |i|
            z = z0 + (i + 1) * gap + i * @t
            add("Đợt #{tag}-#{i + 1}", :shelf, sec[:x], SHELF_SETBACK, z,
                sec[:width], inner_depth - SHELF_SETBACK, @t, edges: :front)
          end
        end

        def build_drawer_fronts(tag, fx0, fx1, z0, count, height)
          count.times do |i|
            z = z0 + i * height
            add("Mặt hộc #{tag}-#{i + 1}", :drawer_front,
                fx0 + @gap / 2, -@dt, z + @gap / 2,
                fx1 - fx0 - @gap, @dt, height - @gap, 'door', edges: :all)
          end
        end

        # Hộp hộc: mặt trước ở y = 0, lùi khe ray mỗi bên, đáy hộp thấp nhất giữa 2 thành,
        # hậu hộp đặt trên đáy. Không sinh hộp nếu khoang quá hẹp hoặc hộc quá thấp.
        def build_drawer_boxes(tag, sec, z0, count, height, fixed_z)
          return unless count.positive?
          if sec[:width] <= 2 * @slide_gap + 2 * @t
            add_note(DrawerSlide.narrow_note(tag))
            return
          end

          count.times do |i|
            slot = z0 + i * height
            box_z0 = slot + 20
            box_z0 = [box_z0, inner_z0].max if i.zero?
            box_z1 = slot + height - 20
            box_z1 = [box_z1, fixed_z].min if fixed_z && i == count - 1
            box_h = box_z1 - box_z0
            if box_h - @t < MIN_BOX_INNER_HEIGHT || @slide_length <= @t
              note_low_drawer("#{tag}-#{i + 1}")
              next
            end

            add_drawer_box("#{tag}-#{i + 1}", sec[:x] + @slide_gap, sec[:width] - 2 * @slide_gap, box_z0, box_h)
          end
        end

        def note_low_drawer(label)
          add_note(DrawerSlide.low_note(label, @t))
        end

        def add_note(text)
          @spec['notes'] = Array(@spec['notes']) + [text]
        end

        def add_drawer_box(label, x0, outer_w, z0, h)
          inner_w = outer_w - 2 * @t
          add("Thành hộc #{label} trái", :drawer_side, x0, 0, z0, @t, @slide_length, h)
          add("Thành hộc #{label} phải", :drawer_side, x0 + outer_w - @t, 0, z0, @t, @slide_length, h)
          add("Đáy hộc #{label}", :drawer_bottom, x0 + @t, 0, z0, inner_w, @slide_length - @t, @t)
          add("Hậu hộc #{label}", :drawer_back, x0 + @t, @slide_length - @t, z0 + @t, inner_w, @t, h - @t)
        end

        def build_doors(tag, fx0, fx1, z0, z1, count)
          return unless count.positive? && z1 - z0 > 50

          door_w = (fx1 - fx0) / count
          count.times do |i|
            add("Cánh #{tag}-#{i + 1}", :door,
                fx0 + i * door_w + @gap / 2, -@dt, z0 + @gap / 2,
                door_w - @gap, @dt, z1 - z0 - @gap, 'door', edges: :all)
          end
        end

        def build_countertop
          front = -@dt - COUNTERTOP_OVERHANG
          add('Mặt bàn', :countertop, 0, front, @h,
              @w, @d - front, COUNTERTOP_THICKNESS, 'countertop')
        end
      end
    end
  end
end
