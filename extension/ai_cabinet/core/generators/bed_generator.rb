# frozen_string_literal: true

require_relative '../panel'

module AICabinet
  module Core
    module Generators
      # Sinh các chi tiết của giường dạng hộp ván:
      # đầu giường, cuối giường, 2 thành, 2 thanh đỡ, nan phản, đà giữa, nệm.
      #
      # Hệ trục: cuối giường ở y = 0, đầu giường ở phía sau (y lớn).
      class BedGenerator
        CLEARANCE = 10.0       # khe hở giữa nệm và khung (mỗi bên)
        RAIL_HEIGHT = 200.0    # bản thành giường
        LEDGER = 30.0          # thanh đỡ nan (vuông 30x30)
        LEDGER_DROP = 130.0    # mặt trên thanh đỡ thấp hơn mặt thành
        SLAT_WIDTH = 70.0
        SLAT_THICKNESS = 15.0
        MATTRESS_HEIGHT = 200.0
        CENTER_BEAM_MIN_WIDTH = 1400.0

        def self.call(spec)
          new(spec).panels
        end

        def initialize(spec)
          @bed = spec['bed']
          @t = spec['material']['thickness'].to_f
          @mw = @bed['mattress_width'].to_f
          @ml = @bed['mattress_length'].to_f
          @fh = @bed['frame_height'].to_f
          @w = @mw + 2 * CLEARANCE + 2 * @t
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
          beam_w = 30.0
          beam_z = ledger_top - beam_h
          cx = @w / 2 - beam_w / 2
          add('Đà giữa', :center_beam, cx, @t, beam_z, beam_w, inner_len, beam_h, 'solid_wood')
          add('Chân giữa', :leg, @w / 2 - 20, @l / 2 - 20, 0, 40, 40, beam_z, 'solid_wood')
        end
      end
    end
  end
end
