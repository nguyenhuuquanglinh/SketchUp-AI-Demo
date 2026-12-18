# frozen_string_literal: true

module AIFurniture
  module Drawing
    # Hình chữ nhật của một tấm trong một hình chiếu (mm mô hình): u ngang, v đứng (hướng lên).
    Rect = Struct.new(:name, :role, :material, :u, :v, :w, :h, keyword_init: true) do
      def max_u
        u + w
      end

      def max_v
        v + h
      end
    end

    # Một hình chiếu: các hình chữ nhật đã sắp xa → gần (vẽ theo thứ tự này thì tấm gần che tấm xa).
    View = Struct.new(:key, :title, :rects, keyword_init: true) do
      def min_u
        rects.map(&:u).min
      end

      def max_u
        rects.map(&:max_u).max
      end

      def min_v
        rects.map(&:v).min
      end

      def max_v
        rects.map(&:max_v).max
      end

      def width
        max_u - min_u
      end

      def height
        max_v - min_v
      end
    end

    # Chiếu danh sách Panel (hệ trục lõi: x rộng, y sâu từ trước ra sau, z cao) thành 3 hình chiếu
    # kiểu góc chiếu thứ ba:
    #   đứng  : nhìn từ trước,   u = x, v = z, tấm y nhỏ gần hơn
    #   cạnh  : nhìn từ phải,    u = y (mặt trước bên trái), v = z, tấm x lớn gần hơn
    #   bằng  : nhìn từ trên,    u = x, v = y (mặt trước ở dưới), tấm z lớn gần hơn
    module Geometry
      TITLES = { front: 'Hình chiếu đứng', side: 'Hình chiếu cạnh (nhìn từ phải)',
                 top: 'Hình chiếu bằng' }.freeze

      PROJECTIONS = {
        front: { u: :x, v: :z, w: :size_x, h: :size_z, near: ->(p) { -p.y } },
        side: { u: :y, v: :z, w: :size_y, h: :size_z, near: ->(p) { p.max_x } },
        top: { u: :x, v: :y, w: :size_x, h: :size_y, near: ->(p) { p.max_z } }
      }.freeze

      module_function

      def views(panels)
        PROJECTIONS.to_h { |key, proj| [key, project(key, panels, proj)] }
      end

      def project(key, panels, proj)
        ordered = panels.each_with_index.sort_by { |p, i| [proj[:near].call(p), i] }.map(&:first)
        rects = ordered.map do |p|
          Rect.new(name: p.name, role: p.role.to_s, material: p.material,
                   u: p.public_send(proj[:u]), v: p.public_send(proj[:v]),
                   w: p.public_send(proj[:w]), h: p.public_send(proj[:h]))
        end
        View.new(key: key, title: TITLES.fetch(key), rects: rects)
      end
    end
  end
end
