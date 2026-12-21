# frozen_string_literal: true

require 'prawn'

module AIFurniture
  module Drawing
    # Đo chữ (mm giấy) bằng đúng font nhúng trong PDF, để Layout xếp chỗ cho tên hình chiếu và chữ số
    # kích thước trước khi vẽ. Một tài liệu Prawn dùng chung, khoá Mutex (server chạy nhiều luồng);
    # kết quả nhớ lại theo (chữ, cỡ, đậm).
    module TextMetrics
      FONT = 'DejaVuSansCondensed'
      FONT_DIR = File.expand_path('../../../assets/fonts', __dir__)
      MM = 72.0 / 25.4

      @lock = Mutex.new
      @widths = {}
      @extents = {}

      class << self
        # Bề rộng chữ (mm).
        def width(text, size:, bold: false)
          key = [text, size, bold]
          @lock.synchronize do
            @widths[key] ||= with_font(bold) { document.width_of(text, size: size) } / MM
          end
        end

        # [phần trên đường chân chữ, phần dưới đường chân chữ] (mm, cả hai dương): khung đủ chứa dấu
        # tiếng Việt phía trên và chân chữ g / y phía dưới.
        def extents(size:, bold: false)
          key = [size, bold]
          @lock.synchronize do
            @extents[key] ||= with_font(bold) do
              font = document.font
              # Font#ascender / descender / line_gap (point, dương) theo cỡ đang đặt; đổi sang cỡ cần đo.
              # Phần trên lấy cả line_gap (≈ 0,96 em với DejaVu): dấu tiếng Việt chồng hai tầng (ầ, ẫ) cao
              # hơn ascender (0,76 em).
              scale = size.to_f / document.font_size
              [(font.ascender + font.line_gap) * scale / MM, font.descender.abs * scale / MM]
            end
          end
        end

        private

        # Prawn::Document#font trả về font chứ không phải kết quả khối: giữ kết quả riêng.
        def with_font(bold)
          result = nil
          document.font(FONT, style: bold ? :bold : :normal) { result = yield }
          result
        end

        def document
          @document ||= begin
            doc = Prawn::Document.new(margin: 0)
            doc.font_families.update(
              FONT => { normal: File.join(FONT_DIR, "#{FONT}.ttf"), bold: File.join(FONT_DIR, "#{FONT}-Bold.ttf") }
            )
            doc
          end
        end
      end
    end
  end
end
