# frozen_string_literal: true

require_relative '../db_test_helper'
require 'cgi'
require 'zip'
require 'stringio'

class CutListRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  XLSX_TYPE = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
  CORE_SPEC = {
    'type' => 'wardrobe',
    'cabinet' => { 'sections' => [{ 'width_ratio' => 1, 'shelves' => 2, 'doors' => 2, 'drawers' => 2,
                                    'drawer_height' => 180 }] }
  }.freeze
  SPEC = { 'type' => 'wardrobe', 'name' => 'Tủ "áo"/2 cánh' }.freeze

  def test_post_csv
    post_json '/api/v1/cut-list/export?format=csv', 'spec' => SPEC
    assert_equal 200, last_response.status
    assert_equal 'text/csv; charset=utf-8', last_response.headers['Content-Type']
    assert last_response.body.dup.force_encoding('UTF-8').start_with?("﻿")
    disposition = last_response.headers['Content-Disposition']
    assert_includes disposition, 'attachment; filename="bang-cat.csv"'
    assert_includes disposition, "filename*=UTF-8''#{CGI.escape('Tủ -áo--2 cánh - bảng cắt.csv').gsub('+', '%20')}"
  end

  def test_post_xlsx
    post_json '/api/v1/cut-list/export?format=xlsx', 'spec' => SPEC
    assert_equal 200, last_response.status
    assert_equal XLSX_TYPE, last_response.headers['Content-Type']
    assert last_response.body.start_with?('PK')
    assert_includes last_response.headers['Content-Disposition'], 'filename="bang-cat.xlsx"'
    assert_includes last_response.headers['Content-Disposition'], '%20-%20b%E1%BA%A3ng%20c%E1%BA%AFt.xlsx'
  end

  def test_post_other_format_is_422
    post_json '/api/v1/cut-list/export?format=pdf', 'spec' => SPEC
    assert_equal 422, last_response.status
    assert_equal ['format phải là csv hoặc xlsx'], json['errors']
    post_json '/api/v1/cut-list/export', 'spec' => SPEC
    assert_equal 422, last_response.status
  end

  def test_post_invalid_spec_is_422
    post_json '/api/v1/cut-list/export?format=csv', 'spec' => { 'type' => 'wardrobe', 'cabinet' => { 'width' => 50 } }
    assert_equal 422, last_response.status
    refute_empty json['errors']
  end

  def test_get_saved_design_json_and_csv
    id = repo.create(name: 'Tủ lưu', spec: valid_spec, revision: { source: 'manual' })[:id]
    get "/api/v1/designs/#{id}/cut-list?format=json"
    assert_equal 200, last_response.status
    assert(json['cut_list']['rows'].any? { |r| r['name'] == 'Hông × 2' })
    get "/api/v1/designs/#{id}/cut-list?format=csv"
    assert_equal 200, last_response.status
    assert_equal 'text/csv; charset=utf-8', last_response.headers['Content-Type']
  end

  def test_get_other_format_is_422
    id = repo.create(name: 'Tủ lưu', spec: valid_spec, revision: { source: 'manual' })[:id]
    get "/api/v1/designs/#{id}/cut-list?format=pdf"
    assert_equal 422, last_response.status
    assert_equal ['format phải là csv hoặc xlsx'], json['errors']
  end

  def test_get_missing_design_is_404
    get '/api/v1/designs/999999/cut-list?format=json'
    assert_equal 404, last_response.status
  end

  def test_post_export_applies_active_workshop_and_get_keeps_saved
    id = repo.create(name: 'Tủ lưu', spec: valid_spec, revision: { source: 'manual' })[:id]
    post_json '/api/v1/workshops',
              'name' => 'Xưởng A',
              'materials' => [{ 'name' => 'MDF lõi xanh', 'color' => '#DDE5D8', 'thickness' => 17,
                                'sheet_length' => 2440, 'sheet_width' => 1220, 'is_default' => true, 'note' => '' }],
              'back_thickness' => 6, 'door_gap' => 4, 'drawer_slide_gap' => 13,
              'drawer_slide_length' => 350, 'edge_banding' => 'exposed'
    post "/api/v1/workshops/#{json['workshop']['id']}/activate"
    post_json '/api/v1/cut-list/export?format=csv', 'spec' => SPEC
    assert_equal 200, last_response.status
    post_json '/api/v1/cut-list/export?format=csv', 'spec' => SPEC, 'design_id' => id
    assert_equal 200, last_response.status
    post_json '/api/v1/cut-list/export?format=csv', 'spec' => SPEC, 'design_id' => 999_999
    assert_equal 404, last_response.status
    get "/api/v1/designs/#{id}/cut-list?format=json"
    assert_equal 200, last_response.status
  end

  def test_get_saved_design_json_includes_hardware
    spec = AICabinet::Core::FurnitureFactory.build(CORE_SPEC).spec
    id = repo.create(name: 'Tủ lưu', spec: spec, revision: { source: 'manual' })[:id]
    get "/api/v1/designs/#{id}/cut-list?format=json"
    assert_equal %w[Bản\ lề Ray\ hộc\ kéo\ 350\ mm Tay\ nắm], json['hardware'].map { |h| h['name'] }
    rows = json['cut_list']['rows']
    refute_empty rows
    assert(rows.all? { |r| AICabinet::Core::CutList::ROLE_LABELS.key?(r['role']) }, rows.map { |r| r['role'] }.inspect)
  end

  def test_xlsx_routes_include_hardware_sheet
    post_json '/api/v1/cut-list/export?format=xlsx', 'spec' => CORE_SPEC
    assert_includes workbook_xml(last_response.body), 'name="Phụ kiện"'
    id = repo.create(name: 'Tủ lưu', spec: AICabinet::Core::FurnitureFactory.build(CORE_SPEC).spec,
                     revision: { source: 'manual' })[:id]
    get "/api/v1/designs/#{id}/cut-list?format=xlsx"
    assert_includes workbook_xml(last_response.body), 'name="Phụ kiện"'
  end

  def test_xlsx_for_bed_has_no_hardware_sheet
    post_json '/api/v1/cut-list/export?format=xlsx', 'spec' => { 'type' => 'bed' }
    refute_includes workbook_xml(last_response.body), 'Phụ kiện'
  end

  def workbook_xml(binary)
    Zip::File.open_buffer(StringIO.new(binary)) { |zip| return zip.read('xl/workbook.xml').dup.force_encoding('UTF-8') }
  end
end
