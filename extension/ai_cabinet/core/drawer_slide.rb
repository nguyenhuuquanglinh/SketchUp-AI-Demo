# frozen_string_literal: true

module AICabinet
  module Core
    # Ray hộc kéo: chiều dài ray vừa lòng tủ và các ghi chú do lõi tự sinh về hộc.
    module DrawerSlide
      STEP = 50
      CLEARANCE = 10 # ray ngắn hơn lòng tủ tối thiểu 10 mm

      SLIDE_NOTE_PATTERN = /\ARay [\d.]+ mm không vừa lòng tủ sâu [\d.]+ mm, dùng ray [\d.]+ mm\z/.freeze
      LOW_NOTE_PATTERN = /\AHộc K\d+-\d+ quá thấp để làm hộp với ván [\d.]+ mm\z/.freeze
      NARROW_NOTE_PATTERN = /\AKhoang K\d+ quá hẹp để làm hộp hộc\z/.freeze
      # Ghi chú lõi tự sinh (FurnitureFactory gỡ rồi tính lại mỗi lần build).
      NOTE_PATTERN = Regexp.union(SLIDE_NOTE_PATTERN, LOW_NOTE_PATTERN, NARROW_NOTE_PATTERN)

      module_function

      # spec đã qua Defaults.apply → [chiều dài ray (mm), ghi chú hoặc nil]
      def fit(spec)
        wanted = spec['production']['drawer_slide_length'].to_f
        inner_depth = spec['cabinet']['depth'].to_f - spec['material']['back_thickness'].to_f
        return [fmt(wanted), nil] unless inner_depth - CLEARANCE < wanted

        usable = (((inner_depth - CLEARANCE) / STEP).floor * STEP)
        [usable, "Ray #{fmt(wanted)} mm không vừa lòng tủ sâu #{fmt(inner_depth)} mm, dùng ray #{fmt(usable)} mm"]
      end

      def low_note(tag, thickness)
        "Hộc #{tag} quá thấp để làm hộp với ván #{fmt(thickness)} mm"
      end

      def narrow_note(tag)
        "Khoang #{tag} quá hẹp để làm hộp hộc"
      end

      def note?(text)
        text.is_a?(String) && text.match?(NOTE_PATTERN)
      end

      def drawers?(spec)
        cabinet = spec['cabinet']
        return false unless cabinet.is_a?(Hash)

        Array(cabinet['sections']).any? { |s| s.is_a?(Hash) && s['drawers'].to_i.positive? }
      end

      # 294.0 → 294, 294.5 → 294.5
      def fmt(value)
        r = value.to_f.round(1)
        r == r.to_i ? r.to_i : r
      end
    end
  end
end
