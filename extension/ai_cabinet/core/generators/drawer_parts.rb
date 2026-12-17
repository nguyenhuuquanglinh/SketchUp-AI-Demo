# frozen_string_literal: true

require_relative '../panel'

module AICabinet
  module Core
    module Generators
      # Hộp hộc kéo dùng chung cho tủ, bàn học và giường (cấu tạo US-3):
      # 2 thành hộc, đáy hộc lọt giữa 2 thành, hậu hộc đặt trên đáy.
      #
      #   DrawerParts.box('K1-1', origin: [x, y, z], width: 540, depth: 350, height: 160,
      #                   thickness: 17, axis: :y) # => [Panel × 4]
      #
      # origin là góc nhỏ nhất của hộp; width là bề ngang hộp (gồm 2 thành),
      # depth là chiều sâu hộp (= chiều dài ray), height là chiều cao thành.
      # axis là trục hộp kéo ra: :y (tủ, bàn — mặt hộc ở phía y nhỏ) hoặc :x (giường).
      # flip: true khi mặt hộc ở phía trục lớn (ngăn bên phải giường).
      # "Thành hộc ... trái / phải" theo góc nhìn đứng trước mặt hộc.
      module DrawerParts
        module_function

        def box(label, origin:, width:, depth:, height:, thickness:, axis:, flip: false)
          # Giữ nguyên kiểu số của nơi gọi (0 vẫn là 0, không thành 0.0) để danh sách tấm không đổi.
          x0, y0, z0 = origin
          inner_w = width - 2 * thickness
          parts =
            case axis
            when :y then along_y(label, x0, y0, z0, width, depth, height, thickness, inner_w)
            when :x then along_x(label, x0, y0, z0, width, depth, height, thickness, inner_w, flip)
            else raise ArgumentError, "axis phải là :x hoặc :y (nhận: #{axis.inspect})"
            end
          parts.map { |args| Panel.new(*args, 'carcass', nil) }
               .select { |p| p.size_x.positive? && p.size_y.positive? && p.size_z.positive? }
        end

        def along_y(label, x0, y0, z0, w, d, h, t, inner_w)
          [
            ["Thành hộc #{label} trái", :drawer_side, x0, y0, z0, t, d, h],
            ["Thành hộc #{label} phải", :drawer_side, x0 + w - t, y0, z0, t, d, h],
            ["Đáy hộc #{label}", :drawer_bottom, x0 + t, y0, z0, inner_w, d - t, t],
            ["Hậu hộc #{label}", :drawer_back, x0 + t, y0 + d - t, z0 + t, inner_w, t, h - t]
          ]
        end

        # Hộp nằm ngang giường: bề ngang theo y, chiều sâu theo x.
        # Mặt hộc ở x nhỏ (flip = false) thì người nhìn hướng +x, tay trái ở phía y lớn.
        def along_x(label, x0, y0, z0, w, d, h, t, inner_w, flip)
          low_y = y0
          high_y = y0 + w - t
          left_y, right_y = flip ? [low_y, high_y] : [high_y, low_y]
          bottom_x = flip ? x0 + t : x0
          back_x = flip ? x0 : x0 + d - t
          [
            ["Thành hộc #{label} trái", :drawer_side, x0, left_y, z0, d, t, h],
            ["Thành hộc #{label} phải", :drawer_side, x0, right_y, z0, d, t, h],
            ["Đáy hộc #{label}", :drawer_bottom, bottom_x, y0 + t, z0, d - t, inner_w, t],
            ["Hậu hộc #{label}", :drawer_back, back_x, y0 + t, z0 + t, t, inner_w, h - t]
          ]
        end
      end
    end
  end
end
