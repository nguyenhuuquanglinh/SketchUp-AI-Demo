# frozen_string_literal: true

require_relative '../panel'
require_relative '../drawer_slide'
require_relative 'drawer_parts'

module AICabinet
  module Core
    module Generators
      # Bàn học dùng khối `cabinet`, đúng 1 khoang; sections[0].drawers = số hộc treo (0–2).
      #
      #   - 2 hông cao (cao - dày mặt); mặt bàn ván đặt trên 2 hông, vào bảng cắt, dán 4 cạnh.
      #   - Vách yếm cao 350, sát mép sau, ngay dưới mặt bàn, lọt giữa 2 hông.
      #   - Cột hộc treo rộng lòng 400 bên phải, "Vách treo" ngăn với chỗ để chân;
      #     vách treo cao bằng tổng cao hộc, sâu tới vách yếm.
      #   - Hộc xếp từ trên xuống; mặt hộc phủ ngoài (y < 0), phủ hết hông phải và vách treo;
      #     hộp hộc theo US-3 (cao = hộc - 40, lùi khe ray mỗi bên).
      class DeskGenerator
        DRAWER_COLUMN = 400   # lòng cột hộc (mm)
        MODESTY_HEIGHT = 350  # vách yếm (mm)
        KNEE_CLEARANCE = 450  # khoảng để chân tối thiểu dưới hộc (mm)
        MIN_LEG_ROOM = 500    # rộng chỗ để chân tối thiểu (mm)
        DRAWER_BOX_GAP = 20   # hộp lùi 20 mm so với ô hộc (trên và dưới), như US-3
        MIN_BOX_INNER_HEIGHT = 40.0
        TAG = 'K1'

        # Rộng bàn tối thiểu khi có hộc: 2 hông + cột hộc + vách treo + chỗ để chân.
        def self.min_width(thickness)
          3 * thickness.to_f + DRAWER_COLUMN + MIN_LEG_ROOM
        end

        # Tổng cao hộc tối đa: lòng dưới mặt bàn trừ khoảng để chân.
        def self.max_drawers_height(height, thickness)
          height.to_f - thickness.to_f - KNEE_CLEARANCE
        end

        # slide_length: chiều dài ray đã tính (FurnitureFactory truyền vào); nil thì tự tính.
        def self.call(spec, slide_length: nil)
          new(spec, slide_length: slide_length).panels
        end

        def initialize(spec, slide_length: nil)
          @spec = spec
          cab = spec['cabinet']
          mat = spec['material']
          @t = mat['thickness'].to_f
          @dt = mat['door_thickness'].to_f
          @w = cab['width'].to_f
          @h = cab['height'].to_f
          @d = cab['depth'].to_f
          @gap = spec['production']['door_gap'].to_f
          @slide_gap = spec['production']['drawer_slide_gap'].to_f
          @slide_length = (slide_length || DrawerSlide.fit(spec)[0]).to_f
          section = cab['sections'][0]
          @drawers = section['drawers'].to_i
          @drawer_h = section['drawer_height'].to_f
          @panels = []
        end

        def panels
          top_z = @h - @t # mặt dưới mặt bàn
          add('Mặt bàn', :desk_top, 0, 0, top_z, @w, @d, @t, edges: :all)
          add('Hông trái', :side, 0, 0, 0, @t, @d, top_z, edges: :front)
          add('Hông phải', :side, @w - @t, 0, 0, @t, @d, top_z, edges: :front)
          add('Vách yếm', :modesty, @t, @d - @t, top_z - MODESTY_HEIGHT, @w - 2 * @t, @t, MODESTY_HEIGHT, edges: :front)
          build_drawer_column(top_z) if @drawers.positive?
          @panels
        end

        private

        def add(name, role, x, y, z, sx, sy, sz, material = 'carcass', edges: nil)
          return if sx <= 0 || sy <= 0 || sz <= 0

          @panels << Panel.new(name, role, x, y, z, sx, sy, sz, material, edges)
        end

        def build_drawer_column(top_z)
          col_x = @w - @t - DRAWER_COLUMN # mép trái lòng cột hộc
          divider_x = col_x - @t
          column_h = @drawers * @drawer_h
          add('Vách treo', :divider, divider_x, 0, top_z - column_h, @t, @d - @t, column_h, edges: :front)

          fx0 = divider_x # mặt hộc phủ hết vách treo
          fx1 = @w        # và hết hông phải
          @drawers.times do |i|
            label = "#{TAG}-#{i + 1}"
            slot_z = top_z - (i + 1) * @drawer_h
            add("Mặt hộc #{label}", :drawer_front, fx0 + @gap / 2, -@dt, slot_z + @gap / 2,
                fx1 - fx0 - @gap, @dt, @drawer_h - @gap, 'door', edges: :all)
            build_box(label, col_x, slot_z)
          end
        end

        def build_box(label, col_x, slot_z)
          box_h = @drawer_h - 2 * DRAWER_BOX_GAP
          if box_h - @t < MIN_BOX_INNER_HEIGHT || @slide_length <= @t
            @spec['notes'] = Array(@spec['notes']) + [DrawerSlide.low_note(label, @t)]
            return
          end

          @panels.concat(DrawerParts.box(label, origin: [col_x + @slide_gap, 0, slot_z + DRAWER_BOX_GAP],
                                                width: DRAWER_COLUMN - 2 * @slide_gap, depth: @slide_length,
                                                height: box_h, thickness: @t, axis: :y))
        end
      end
    end
  end
end
