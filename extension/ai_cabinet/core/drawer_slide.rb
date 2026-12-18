# frozen_string_literal: true

module AICabinet
  module Core
    # Ray hộc kéo: chiều dài ray vừa lòng tủ và các ghi chú do lõi tự sinh về hộc.
    module DrawerSlide
      STEP = 50
      CLEARANCE = 10 # ray ngắn hơn lòng tủ tối thiểu 10 mm
      MIN_LENGTH = 250 # ray ngắn nhất có bán (chủ dự án duyệt 2026-12-18)
      MIN_INNER_DEPTH = MIN_LENGTH + CLEARANCE # lòng sâu tối thiểu để lắp ray ngắn nhất

      BED_TYPES = %w[bed bed_drawers].freeze
      SLIDE_NOTE_PATTERN = /\ARay [\d.]+ mm không vừa lòng (tủ sâu [\d.]+ mm|bàn sâu [\d.]+ mm|giường \(mỗi bên [\d.]+ mm\)), dùng ray [\d.]+ mm\z/.freeze
      LOW_NOTE_PATTERN = /\AHộc K\d+-\d+ quá thấp để làm hộp với ván [\d.]+ mm\z/.freeze
      NARROW_NOTE_PATTERN = /\AKhoang K\d+ quá hẹp để làm hộp hộc\z/.freeze
      # Ghi chú lõi tự sinh (FurnitureFactory gỡ rồi tính lại mỗi lần build).
      NOTE_PATTERN = Regexp.union(SLIDE_NOTE_PATTERN, LOW_NOTE_PATTERN, NARROW_NOTE_PATTERN)

      module_function

      # Lòng sâu cho ray (mm), theo nhóm loại:
      #   giường: nửa rộng khung - nửa đà giữa - dày mặt hộc;
      #   bàn học: sâu - dày ván (vách yếm);
      #   tủ: sâu - dày hậu.
      def available_depth(spec)
        mat = spec['material']
        if bed?(spec)
          # Nạp muộn: bed_generator.rb require file này, nạp ở đầu file sẽ thành vòng require.
          require_relative 'generators/bed_generator'
          bed_class = Generators::BedGenerator
          width = bed_class.frame_width(spec['bed'], mat['thickness'])
          return width / 2 - bed_class::CENTER_BEAM_WIDTH / 2 - mat['door_thickness'].to_f
        end

        back = spec['type'] == 'desk' ? mat['thickness'] : mat['back_thickness']
        spec['cabinet']['depth'].to_f - back.to_f
      end

      # spec đã qua Defaults.apply → [chiều dài ray (mm), ghi chú hoặc nil]
      def fit(spec)
        wanted = spec['production']['drawer_slide_length'].to_f
        inner_depth = available_depth(spec)
        return [fmt(wanted), nil] unless inner_depth - CLEARANCE < wanted

        usable = (((inner_depth - CLEARANCE) / STEP).floor * STEP)
        room = if bed?(spec) then "giường (mỗi bên #{fmt(inner_depth)} mm)"
               elsif spec['type'] == 'desk' then "bàn sâu #{fmt(inner_depth)} mm"
               else "tủ sâu #{fmt(inner_depth)} mm"
               end
        [usable, "Ray #{fmt(wanted)} mm không vừa lòng #{room}, dùng ray #{fmt(usable)} mm"]
      end

      def bed?(spec)
        BED_TYPES.include?(spec['type'])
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
        bed = spec['bed']
        return bed.is_a?(Hash) && bed['drawers'].to_i.positive? if bed?(spec)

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
