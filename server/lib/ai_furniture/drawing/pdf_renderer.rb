# frozen_string_literal: true

require 'prawn'
require 'prawn/table'

module AIFurniture
  module Drawing
    # Bản vẽ 2D → PDF (Prawn). Font DejaVu Sans Condensed nhúng để hiện tiếng Việt có dấu.
    module PdfRenderer
      FONT = 'DejaVuSansCondensed'
      FONT_DIR = File.expand_path('../../../assets/fonts', __dir__)
      PAPERS = { 'a3' => 'A3', 'a4' => 'A4' }.freeze

      module_function

      # Tài liệu Prawn rỗng, khổ ngang, lề 0 (bản vẽ tự đặt lề theo mm), đã đăng ký font.
      def document(paper:)
        doc = Prawn::Document.new(page_size: PAPERS.fetch(paper), page_layout: :landscape, margin: 0,
                                  info: { Creator: 'AI Furniture', Producer: 'AI Furniture' })
        doc.font_families.update(
          FONT => { normal: File.join(FONT_DIR, "#{FONT}.ttf"), bold: File.join(FONT_DIR, "#{FONT}-Bold.ttf") }
        )
        doc.font(FONT)
        doc
      end
    end
  end
end
