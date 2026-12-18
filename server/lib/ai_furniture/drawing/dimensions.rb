# frozen_string_literal: true

module AIFurniture
  module Drawing
    # Một đường kích thước trong một hình chiếu (mm mô hình).
    #   axis :h đo theo u (ngang), :v đo theo v (đứng); a < b là hai đầu đo.
    #   Ngoài hình: side (:bottom, :top, :left, :right) + level (0 = sát hình nhất).
    #   Trong hình: at = toạ độ của đường dóng (u với :v, v với :h); side / level nil.
    Dim = Struct.new(:axis, :a, :b, :side, :level, :at, :label, keyword_init: true) do
      def value
        (b - a).round
      end

      def inside?
        !at.nil?
      end

      def text
        label ? "#{label} #{value}" : value.to_s
      end
    end

    # Kích thước chính của 3 hình chiếu, suy từ danh sách tấm (không phụ thuộc loại nội thất):
    #   đứng : bao rộng (dưới), bao cao (trái), rộng lòng từng khoang giữa hông / vách (trên),
    #          trong mỗi khoang: lòng giữa các tấm nằm ngang ngoài vùng hộc + cao từng mặt hộc
    #   cạnh : sâu thùng (hông) + bao sâu (dưới), chiều cao đầu / cuối / thành giường + bao cao (phải)
    #   bằng : bao rộng (trên), bao sâu (trái)
    # Kích thước bao luôn ở bậc ngoài cùng của cạnh đó.
    module Dimensions
      SEPARATORS = %w[side divider].freeze
      HORIZONTALS = %w[bottom top shelf desk_top].freeze
      BED_HEIGHTS = { 'side_rail' => 'Thành giường', 'footboard' => 'Cuối giường',
                      'headboard' => 'Đầu giường' }.freeze
      EPS = 0.5

      module_function

      def for(views, panels)
        {
          front: front(views[:front], panels),
          side: side(views[:side], panels),
          top: top(views[:top])
        }
      end

      def front(view, panels)
        sections = sections(panels)
        dims = sections.map { |x0, x1| Dim.new(axis: :h, a: x0, b: x1, side: :top, level: 0) }
        sections.each { |x0, x1| dims.concat(section_heights(panels, x0, x1)) }
        dims << overall(view, :h, :bottom, 0)
        dims << overall(view, :v, :left, 0)
      end

      def side(view, panels)
        dims = []
        sides = panels.select { |p| p.role.to_s == 'side' }
        depth = sides.max_by(&:size_y)
        if depth && (depth.size_y - view.width).abs > EPS
          dims << Dim.new(axis: :h, a: depth.y, b: depth.max_y, side: :bottom, level: 0)
        end
        dims << overall(view, :h, :bottom, dims.size)
        heights = bed_heights(panels)
        heights.each_with_index do |(value, label), i|
          dims << Dim.new(axis: :v, a: 0.0, b: value, side: :right, level: i, label: label)
        end
        dims << overall(view, :v, :right, heights.size)
      end

      def top(view)
        [overall(view, :h, :top, 0), overall(view, :v, :left, 0)]
      end

      def overall(view, axis, side, level)
        a, b = axis == :h ? [view.min_u, view.max_u] : [view.min_v, view.max_v]
        Dim.new(axis: axis, a: a, b: b, side: side, level: level)
      end

      # Khoang = khoảng trống ngang giữa hai hông / vách liền kề: [[x0, x1], ...] trái → phải.
      def sections(panels)
        seps = panels.select { |p| SEPARATORS.include?(p.role.to_s) }.sort_by(&:x)
        seps.each_cons(2).filter_map do |left, right|
          [left.max_x, right.x] if right.x - left.max_x > EPS
        end
      end

      # Trong khoang [x0, x1]: cao từng mặt hộc, và lòng giữa hai tấm nằm ngang liền nhau
      # (bỏ khoảng nằm trong vùng mặt hộc). Đường dóng ở giữa khoang.
      def section_heights(panels, x0, x1)
        mid = (x0 + x1) / 2.0
        covers = ->(p) { p.x <= mid && p.max_x >= mid }
        fronts = panels.select { |p| p.role.to_s == 'drawer_front' && covers.call(p) }.sort_by(&:z)
        flats = panels.select { |p| HORIZONTALS.include?(p.role.to_s) && covers.call(p) }.sort_by(&:z)
        dims = fronts.map { |f| Dim.new(axis: :v, a: f.z, b: f.max_z, at: mid) }
        flats.each_cons(2) do |low, high|
          a = low.max_z
          b = high.z
          next if b - a <= EPS
          next if fronts.any? { |f| [b, f.max_z].min - [a, f.z].max > 1 }

          dims << Dim.new(axis: :v, a: a, b: b, at: mid)
        end
        dims
      end

      # Chiều cao của đầu / cuối / thành giường, gộp các giá trị trùng: [[cao, nhãn], ...] tăng dần.
      def bed_heights(panels)
        by_value = {}
        BED_HEIGHTS.each do |role, label|
          panel = panels.find { |p| p.role.to_s == role }
          next unless panel

          (by_value[panel.max_z.round(1)] ||= []) << label
        end
        by_value.sort.map { |value, labels| [value, labels.join(' / ')] }
      end
    end
  end
end
