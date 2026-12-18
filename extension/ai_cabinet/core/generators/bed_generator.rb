# frozen_string_literal: true

require_relative '../panel'
require_relative '../drawer_slide'
require_relative 'drawer_parts'

module AICabinet
  module Core
    module Generators
      # Sinh các chi tiết của giường dạng hộp ván:
      # đầu giường, cuối giường, 2 thành, 2 thanh đỡ, nan phản, đà giữa, nệm,
      # và ngăn kéo dưới thành giường khi bed.drawers > 0 (giường có ngăn kéo).
      #
      # Hệ trục: cuối giường ở y = 0, đầu giường ở phía sau (y lớn).
      # Dùng DrawerSlide để lấy chiều dài ray.
      class BedGenerator
        CLEARANCE = 10.0       # khe hở giữa nệm và khung (mỗi bên)
        RAIL_HEIGHT = 200.0    # bản thành giường
        LEDGER = 30.0          # thanh đỡ nan (vuông 30x30)
        LEDGER_DROP = 130.0    # mặt trên thanh đỡ thấp hơn mặt thành
        SLAT_WIDTH = 70.0
        SLAT_THICKNESS = 15.0
        MATTRESS_HEIGHT = 200.0
        CENTER_BEAM_MIN_WIDTH = 1400.0
        CENTER_BEAM_WIDTH = 30.0
        DRAWER_FLOOR_GAP = 20       # mặt hộc cách sàn (mm)
        DRAWER_LENGTH = 700         # mỗi ngăn chiếm một ô dài 700 mm theo chiều dài giường
        DRAWER_FOOT_OFFSET = 50     # ô đầu cách mặt trong cuối giường (mm)
        DRAWER_BOX_GAP = 20         # hộp lùi 20 mm so với vùng mặt hộc (trên và dưới), như US-3
        DRAWERS_PER_SIDE = 2

        # Đỉnh hộp hộc = đáy thành giường - 20.
        def self.drawer_box_top(frame_height)
          frame_height.to_f - RAIL_HEIGHT - DRAWER_BOX_GAP
        end

        # Đáy thanh đỡ nan.
        def self.ledger_bottom(frame_height)
          frame_height.to_f - LEDGER_DROP - LEDGER
        end

        # Rộng khung giường (gồm 2 thành).
        def self.frame_width(bed, thickness)
          bed['mattress_width'].to_f + 2 * CLEARANCE + 2 * thickness.to_f
        end

        # slide_length: chiều dài ray đã tính (FurnitureFactory truyền vào); nil thì tự tính khi có ngăn kéo.
        def self.call(spec, slide_length: nil)
          new(spec, slide_length: slide_length).panels
        end

        def initialize(spec, slide_length: nil)
          @spec = spec
          @slide_length = slide_length
          @bed = spec['bed']
          @t = spec['material']['thickness'].to_f
          @mw = @bed['mattress_width'].to_f
          @ml = @bed['mattress_length'].to_f
          @fh = @bed['frame_height'].to_f
          @w = self.class.frame_width(@bed, @t)
          @l = @ml + 2 * CLEARANCE + 2 * @t
          @panels = []
        end

        def panels
          inner_len = @l - 2 * @t
          rail_z = @fh - RAIL_HEIGHT
          ledger_top = @fh - LEDGER_DROP

          add('Đầu giường', :headboard, 0, @l - @t, 0, @w, @t, @bed['headboard_height'].to_f, edges: :front)
          add('Cuối giường', :footboard, 0, 0, 0, @w, @t, @bed['footboard_height'].to_f, edges: :front)
          add('Thành trái', :side_rail, 0, @t, rail_z, @t, inner_len, RAIL_HEIGHT, edges: :front)
          add('Thành phải', :side_rail, @w - @t, @t, rail_z, @t, inner_len, RAIL_HEIGHT, edges: :front)
          add('Thanh đỡ trái', :ledger, @t, @t, ledger_top - LEDGER, LEDGER, inner_len, LEDGER, 'solid_wood')
          add('Thanh đỡ phải', :ledger, @w - @t - LEDGER, @t, ledger_top - LEDGER, LEDGER, inner_len, LEDGER, 'solid_wood')

          build_center_support(inner_len, ledger_top) if @mw >= CENTER_BEAM_MIN_WIDTH
          build_slats(inner_len, ledger_top)
          build_drawers(rail_z)

          if @bed['show_mattress']
            add('Nệm', :mattress, @t + CLEARANCE, @t + CLEARANCE, ledger_top + SLAT_THICKNESS,
                @mw, @ml, MATTRESS_HEIGHT, 'mattress', cut: false)
          end
          @panels
        end

        private

        def add(name, role, x, y, z, sx, sy, sz, material = 'carcass', edges: nil, cut: nil)
          return if sx <= 0 || sy <= 0 || sz <= 0

          @panels << Panel.new(name, role, x, y, z, sx, sy, sz, material, edges, cut)
        end

        def build_slats(inner_len, ledger_top)
          count = @bed['slat_count'].to_i
          return unless count.positive?

          pitch = (inner_len - count * SLAT_WIDTH) / (count + 1)
          count.times do |i|
            y = @t + pitch * (i + 1) + i * SLAT_WIDTH
            add("Nan #{i + 1}", :slat, @t, y, ledger_top, @w - 2 * @t, SLAT_WIDTH, SLAT_THICKNESS, 'solid_wood')
          end
        end

        def build_center_support(inner_len, ledger_top)
          beam_h = 60.0
          beam_w = CENTER_BEAM_WIDTH
          beam_z = ledger_top - beam_h
          cx = @w / 2 - beam_w / 2
          add('Đà giữa', :center_beam, cx, @t, beam_z, beam_w, inner_len, beam_h, 'solid_wood')
          add('Chân giữa', :leg, @w / 2 - 20, @l / 2 - 20, 0, 40, 40, beam_z, 'solid_wood')
        end

        # Ngăn thứ i (đếm từ 0): bên trái nếu i chẵn, bên phải nếu i lẻ; ô thứ i / 2 tính từ phía chân.
        # Mặt hộc dưới thành giường, sát mặt ngoài; hộp mở ngang giường (theo trục x).
        def build_drawers(rail_z)
          count = @bed['drawers'].to_i
          return unless count.positive?

          dt = @spec['material']['door_thickness'].to_f
          gap = @spec['production']['door_gap'].to_f
          slide_gap = @spec['production']['drawer_slide_gap'].to_f
          slide = (@slide_length || DrawerSlide.fit(@spec)[0]).to_f
          box_z0 = DRAWER_FLOOR_GAP + DRAWER_BOX_GAP
          box_h = self.class.drawer_box_top(@fh) - box_z0

          count.times do |i|
            left = i.even?
            slot_y = @t + DRAWER_FOOT_OFFSET + (i / DRAWERS_PER_SIDE) * DRAWER_LENGTH
            label = (i + 1).to_s
            front_x = left ? 0 : @w - dt
            add("Mặt hộc #{label}", :drawer_front, front_x, slot_y + gap / 2, DRAWER_FLOOR_GAP,
                dt, DRAWER_LENGTH - gap, rail_z - DRAWER_FLOOR_GAP - gap, 'door', edges: :all)
            next if box_h <= @t || slide <= @t

            add_runners(label, left, dt, slide, slot_y, rail_z)
            add_drawer_box(label, left, dt, slide, slot_y + @t + slide_gap,
                           DRAWER_LENGTH - 2 * @t - 2 * slide_gap, box_z0, box_h)
          end
        end

        # Vách ray: 2 vách đứng ở hai đầu ô (phía chân, phía đầu) để bắt ray; cao từ mép dưới
        # mặt hộc tới đáy thành giường, sâu theo ray. Hộp nằm giữa, cách mỗi vách một khe ray.
        def add_runners(label, left, dt, depth, slot_y, rail_z)
          x0 = left ? dt : @w - dt - depth
          h = rail_z - DRAWER_FLOOR_GAP
          add("Vách ray #{label} phía chân", :drawer_runner, x0, slot_y, DRAWER_FLOOR_GAP, depth, @t, h)
          add("Vách ray #{label} phía đầu", :drawer_runner, x0, slot_y + DRAWER_LENGTH - @t, DRAWER_FLOOR_GAP, depth, @t, h)
        end

        # Hộp hộc nằm ngang: x0 = mặt trong của mặt hộc, chiều sâu hộp (theo x) = ray.
        def add_drawer_box(label, left, dt, depth, y0, outer_w, z0, h)
          x0 = left ? dt : @w - dt - depth
          @panels.concat(DrawerParts.box(label, origin: [x0, y0, z0], width: outer_w, depth: depth,
                                                height: h, thickness: @t, axis: :x, flip: !left))
        end
      end
    end
  end
end
