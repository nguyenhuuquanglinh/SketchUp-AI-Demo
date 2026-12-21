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

  WARDROBE = {
    'type' => 'wardrobe', 'name' => 'Tủ áo phòng ngủ Đức',
    'cabinet' => { 'sections' => [{ 'shelves' => 2, 'doors' => 2, 'drawers' => 2, 'drawer_height' => 180 }] },
    'notes' => ['Khách muốn tay nắm âm']
  }.freeze

  def render(spec, paper: 'a3', workshop: 'Xưởng Mộc Việt')
    result = AICabinet::Core::FurnitureFactory.build(spec)
    assert result.ok?, result.errors.inspect
    bytes = Renderer.render(spec: result.spec, panels: result.panels,
                            cut_list: AICabinet::Core::CutList.call(result.spec, result.panels),
                            hardware: AICabinet::Core::Hardware.call(result.spec, result.panels),
                            workshop_name: workshop, paper: paper, date: Date.new(2026, 12, 18))
    [bytes, read(bytes)]
  end

  # Chữ xoay (kích thước đứng) bị pdf-reader tách từng ký tự: ghép các run lại, bỏ khoảng trắng.
  def glyphs(page)
    page.runs(merge: false).map(&:text).join.delete(' ')
  end

  def test_first_page_has_three_views_dimensions_and_title_block
    bytes, pdf = render(WARDROBE)
    assert bytes.start_with?('%PDF-')
    assert_operator pdf.page_count, :>=, 2
    page = pdf.pages.first
    text = page.text
    ['Hình chiếu đứng', 'Hình chiếu cạnh (nhìn từ phải)', 'Hình chiếu bằng', 'Tủ áo phòng ngủ Đức',
     'Tủ quần áo', 'Xưởng Mộc Việt', 'MDF thường 17 mm', 'Tỉ lệ 1:15', 'A3', '18/12/2026', 'mm',
     "Trang 1/#{pdf.page_count}"].each { |s| assert_includes text, s }
    all = glyphs(page)
    %w[1200 2000 580 597 1166 177].each { |n| assert_includes all, n }
  end

  def test_following_pages_have_cut_list_summary_hardware_and_notes
    _, pdf = render(WARDROBE)
    rest = pdf.pages.drop(1).map(&:text).join("\n")
    ['Bảng cắt ván', 'Tổng hợp vật liệu', 'Phụ kiện', 'Bản lề', 'Ray hộc kéo 350 mm', 'Hông', 'Dán cạnh',
     'Ghi chú', 'Khách muốn tay nắm âm', "Trang 2/#{pdf.page_count}"].each { |s| assert_includes rest, s }
  end

  def test_bed_has_no_hardware_section_and_shows_bed_heights
    _, pdf = render({ 'type' => 'bed', 'name' => 'Giường 1m6' })
    refute_includes pdf.pages.drop(1).map(&:text).join, 'Phụ kiện'
    assert_includes pdf.pages.drop(1).map(&:text).join, 'Gỗ thanh'
    assert_includes glyphs(pdf.pages.first), 'Đầugiường1000'
  end

  def test_every_type_renders_on_a3_and_a4
    AICabinet::Core::Catalog.types.each do |type|
      %w[a3 a4].each do |paper|
        bytes, pdf = render({ 'type' => type }, paper: paper)
        assert bytes.start_with?('%PDF-'), type
        assert_operator pdf.page_count, :>=, 2, type
        assert_includes pdf.pages.first.text, paper.upcase
      end
    end
  end

  # Chữ số kích thước luôn cỡ 7 pt (không thu nhỏ xuống 4,5 pt khi khoang hẹp): chữ không vừa thì dời chỗ.
  def test_dimension_text_is_never_shrunk_on_narrow_sections
    cabinet = { 'width' => 12 * 100 + 13 * 17, 'height' => 3000, 'depth' => 600,
                'sections' => Array.new(12) { { 'shelves' => 3, 'doors' => 1, 'drawers' => 3, 'drawer_height' => 100 } } }
    %w[a4 a3].each do |paper|
      _, pdf = render({ 'type' => 'wardrobe', 'cabinet' => cabinet }, paper: paper)
      sizes = pdf.pages.first.runs(merge: false).map { |r| r.font_size.round(2) }.uniq
      refute(sizes.any? { |size| size < 7 }, "#{paper}: cỡ chữ #{sizes.sort.inspect}")
    end
  end

  def test_missing_workshop_name_falls_back_to_dash
    _, pdf = render({ 'type' => 'desk' }, workshop: nil)
    text = pdf.pages.first.text
    assert_includes text, 'Bàn học'
    assert_includes text, 'Xưởng: —'
  end
end
