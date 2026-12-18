# frozen_string_literal: true

require_relative '../db_test_helper'
require 'pdf/reader'
require 'stringio'

class DrawingRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  SPEC = { 'type' => 'wardrobe', 'name' => 'Tủ "áo"/2 cánh' }.freeze

  def pdf
    PDF::Reader.new(StringIO.new(last_response.body))
  end

  def assert_pdf(pages: 2)
    assert_equal 200, last_response.status, last_response.body[0, 300]
    assert_equal 'application/pdf', last_response.headers['Content-Type']
    assert last_response.body.start_with?('%PDF-')
    assert_operator pdf.page_count, :>=, pages
  end

  def test_post_unsaved_spec_returns_a3_pdf_with_download_name
    post_json '/api/v1/drawing.pdf', 'spec' => SPEC
    assert_pdf
    disposition = last_response.headers['Content-Disposition']
    assert_includes disposition, 'attachment; filename="ban-ve.pdf"'
    assert_includes disposition, "filename*=UTF-8''#{ERB::Util.url_encode('Tủ -áo--2 cánh - bản vẽ.pdf')}"
    assert_equal [1190.55, 841.89], pdf.pages.first.attributes[:MediaBox][2..3].map { |v| v.round(2) }
    text = pdf.pages.first.text
    assert_includes text, 'Tủ "áo"/2 cánh'
    assert_includes text, 'Khổ A3'
  end

  def test_post_a4
    post_json '/api/v1/drawing.pdf?paper=a4', 'spec' => SPEC
    assert_pdf
    assert_equal [841.89, 595.28], pdf.pages.first.attributes[:MediaBox][2..3].map { |v| v.round(2) }
  end

  def test_post_applies_active_workshop_name
    post_json '/api/v1/workshops',
              'name' => 'Xưởng Bình Dương',
              'materials' => [{ 'name' => 'MDF lõi xanh', 'color' => '#DDE5D8', 'thickness' => 18,
                                'sheet_length' => 2440, 'sheet_width' => 1220, 'is_default' => true, 'note' => '' }],
              'back_thickness' => 6, 'door_gap' => 4, 'drawer_slide_gap' => 13,
              'drawer_slide_length' => 350, 'edge_banding' => 'exposed'
    post "/api/v1/workshops/#{json['workshop']['id']}/activate"
    post_json '/api/v1/drawing.pdf', 'spec' => { 'type' => 'wardrobe' }
    assert_pdf
    text = pdf.pages.first.text
    assert_includes text, 'Xưởng Bình Dương'
    assert_includes text, 'MDF lõi xanh 18 mm'
  end

  # Spec quá lớn (nhiều ghi chú, ghi chú dài) bị chặn trước khi dựng PDF.
  def test_post_oversized_notes_is_422
    post_json '/api/v1/drawing.pdf', 'spec' => SPEC.merge('notes' => Array.new(5000, 'x' * 2000))
    assert_equal 422, last_response.status
    assert_includes json['errors'].join, 'notes có tối đa'
  end

  def test_post_invalid_spec_or_paper_is_422
    post_json '/api/v1/drawing.pdf', 'spec' => { 'type' => 'wardrobe', 'cabinet' => { 'width' => 50 } }
    assert_equal 422, last_response.status
    refute_empty json['errors']
    post_json '/api/v1/drawing.pdf?paper=a5', 'spec' => SPEC
    assert_equal 422, last_response.status
    assert_equal ['paper phải là a3 hoặc a4'], json['errors']
    post_json '/api/v1/drawing.pdf', 'name' => 'x'
    assert_equal 400, last_response.status
  end

  def test_post_with_missing_design_id_is_404
    post_json '/api/v1/drawing.pdf', 'spec' => SPEC, 'design_id' => 999_999
    assert_equal 404, last_response.status
  end

  def test_get_saved_design_uses_saved_spec_and_its_workshop
    workshop = AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection).active!(count: false)
    id = repo.create(name: 'Tủ lưu phòng khách', spec: valid_spec('bookshelf'), workshop_id: workshop[:id],
                     revision: { source: 'manual' })[:id]
    get "/api/v1/designs/#{id}/drawing.pdf"
    assert_pdf
    assert_includes last_response.headers['Content-Disposition'], ERB::Util.url_encode('Tủ lưu phòng khách - bản vẽ.pdf')
    text = pdf.pages.first.text
    assert_includes text, 'Kệ sách'
    assert_includes text, "Xưởng: #{workshop[:name]}"
    get "/api/v1/designs/#{id}/drawing.pdf?paper=a4"
    assert_pdf
    get "/api/v1/designs/#{id}/drawing.pdf?paper=letter"
    assert_equal 422, last_response.status
  end

  def test_get_missing_design_is_404
    get '/api/v1/designs/999999/drawing.pdf'
    assert_equal 404, last_response.status
    assert_equal ['Không có thiết kế này'], json['errors']
    get '/api/v1/designs/abc/drawing.pdf'
    assert_equal 404, last_response.status
  end
end
