# frozen_string_literal: true

require_relative 'drawer_slide'

module AICabinet
  module Core
    # Danh sách phụ kiện theo quy tắc cố định (không vào bảng cắt, không dựng hình).
    module Hardware
      # [chiều cao cánh tối đa (mm), số bản lề / cánh]; cao hơn mức cuối → HINGE_MAX.
      HINGE_RULES = [[900, 2], [1500, 3], [2000, 4]].freeze
      HINGE_MAX = 5

      module_function

      # spec đã qua Defaults.apply, panels là tấm do generator sinh.
      # → [{ name:, unit:, quantity:, detail: }], bỏ dòng số lượng 0.
      def call(spec, panels)
        doors = panels.select { |p| p.role == :door }
        fronts = panels.select { |p| p.role == :drawer_front }
        rows = [hinge_row(doors), slide_row(spec, panels.count { |p| p.role == :drawer_bottom }), handle_row(doors, fronts)]
        rows.compact
      end

      def hinges_for(height)
        rule = HINGE_RULES.find { |max, _| height.round(1) <= max }
        rule ? rule[1] : HINGE_MAX
      end

      def hinge_row(doors)
        return nil if doors.empty?

        groups = doors.group_by { |d| hinges_for(d.size_z) }
        total = groups.sum { |hinges, list| hinges * list.size }
        detail = groups.sort_by { |hinges, _| -hinges }
                       .map { |hinges, list| "#{list.size} cánh × #{hinges}" }.join(', ')
        { name: 'Bản lề', unit: 'cái', quantity: total, detail: detail }
      end

      # Mỗi hộc có hộp (1 đáy hộc) dùng 1 cặp ray; hộc quá thấp / khoang hẹp không có hộp thì không ray.
      def slide_row(spec, boxes)
        return nil if boxes.zero?

        length = DrawerSlide.fmt(DrawerSlide.fit(spec)[0])
        { name: "Ray hộc kéo #{length} mm", unit: 'cặp', quantity: boxes, detail: '1 cặp / hộc' }
      end

      def handle_row(doors, fronts)
        total = doors.size + fronts.size
        return nil if total.zero?

        parts = []
        parts << "#{doors.size} cánh" unless doors.empty?
        parts << "#{fronts.size} mặt hộc" unless fronts.empty?
        { name: 'Tay nắm', unit: 'cái', quantity: total, detail: parts.join(' + ') }
      end
    end
  end
end
