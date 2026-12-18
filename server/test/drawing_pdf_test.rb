# frozen_string_literal: true

require_relative 'test_helper'
require 'pdf/reader'
require 'stringio'

class DrawingPdfTest < Minitest::Test
  Renderer = AIFurniture::Drawing::PdfRenderer

  def read(bytes)
    PDF::Reader.new(StringIO.new(bytes))
  end

  def test_document_embeds_unicode_font_for_vietnamese
    doc = Renderer.document(paper: 'a3')
    doc.text 'Bản vẽ – Tủ quần áo: Hông, Đợt, Cánh, Mặt hộc, Nệm, Đầu giường'
    doc.font(Renderer::FONT, style: :bold) { doc.text 'Xưởng Đức Ưng' }
    pdf = read(doc.render)
    text = pdf.pages.first.text
    assert_includes text, 'Bản vẽ – Tủ quần áo: Hông, Đợt, Cánh, Mặt hộc, Nệm, Đầu giường'
    assert_includes text, 'Xưởng Đức Ưng'
    fonts = pdf.pages.first.fonts.values.map { |f| f[:BaseFont].to_s }
    assert(fonts.all? { |f| f.include?('DejaVuSansCondensed') }, fonts.inspect)
  end

  def test_paper_sizes_are_landscape
    a3 = read(Renderer.document(paper: 'a3').render).pages.first.attributes[:MediaBox]
    a4 = read(Renderer.document(paper: 'a4').render).pages.first.attributes[:MediaBox]
    assert_equal [1190.55, 841.89], a3[2..3].map { |v| v.round(2) }
    assert_equal [841.89, 595.28], a4[2..3].map { |v| v.round(2) }
  end
end
