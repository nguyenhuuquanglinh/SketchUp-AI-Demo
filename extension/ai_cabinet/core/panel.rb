# frozen_string_literal: true

module AICabinet
  module Core
    # Một tấm ván (hoặc khối) dạng hộp chữ nhật, căn theo trục.
    #
    # Hệ trục (giống SketchUp):
    #   X: chiều rộng, trái → phải
    #   Y: chiều sâu, mặt trước (y = 0) → phía sau
    #   Z: chiều cao, sàn (z = 0) → lên trên
    #
    # x, y, z là góc nhỏ nhất của khối; size_x, size_y, size_z là kích thước.
    # Mọi giá trị tính bằng mm.
    Panel = Struct.new(:name, :role, :x, :y, :z, :size_x, :size_y, :size_z, :material,
                        :edges, :cut) do
      # edges: :front (dán cạnh trước), :all (dán 4 cạnh), nil (không dán).
      # cut: false = không vào bảng cắt (vd nệm); nil/true = vào bảng cắt.
      def cut?
        cut != false
      end

      def volume
        size_x * size_y * size_z
      end

      # Kích thước cắt ván: [dài, rộng, dày] — sắp xếp giảm dần.
      def cut_size
        [size_x, size_y, size_z].sort.reverse
      end

      def max_x
        x + size_x
      end

      def max_y
        y + size_y
      end

      def max_z
        z + size_z
      end

      def to_h
        {
          name: name, role: role.to_s, material: material,
          x: x.round(2), y: y.round(2), z: z.round(2),
          size_x: size_x.round(2), size_y: size_y.round(2), size_z: size_z.round(2),
          edges: edges && edges.to_s, cut: cut?
        }
      end
    end
  end
end
