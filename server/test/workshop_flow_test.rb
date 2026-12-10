# frozen_string_literal: true

require_relative 'db_test_helper'
require 'csv'

# Quy tắc xưởng xuyên suốt (AS-2.4, AS-2.7): cùng một spec ở hai xưởng cho cánh khác nhau trong
# bảng cắt và trong lệnh dựng; thiết kế đã lưu giữ nguyên dù xưởng sau đó đổi.
class WorkshopFlowTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  SPEC = { 'type' => 'wardrobe', 'cabinet' => { 'width' => 1200 } }.freeze

  def setup
    @client = TestDoubles::FakeSketchupClient.new('build_furniture' => { 'ok' => true, 'persistent_id' => 1, 'panel_count' => 1 })
    use_sketchup(@client)
  end

  def create_workshop_a(door_gap = 4)
    post_json '/api/v1/workshops',
              'name' => 'Xưởng A',
              'materials' => [{ 'name' => 'MDF lõi xanh', 'color' => '#DDE5D8', 'thickness' => 17,
                                'sheet_length' => 2440, 'sheet_width' => 1220, 'is_default' => true, 'note' => '' }],
              'back_thickness' => 6, 'door_gap' => door_gap, 'drawer_slide_gap' => 13,
              'drawer_slide_length' => 350, 'edge_banding' => 'exposed'
    assert_equal 201, last_response.status
    json['workshop']['id']
  end

  def activate(id)
    post "/api/v1/workshops/#{id}/activate"
    assert_equal 200, last_response.status
  end

  def default_workshop_id
    get '/api/v1/workshops'
    json['workshops'].find { |w| w['name'] == 'Xưởng mặc định' }['id']
  end

  # Chiều rộng cánh trong CSV bảng cắt (cột "Rộng"), và số dòng cánh.
  def csv_door_widths
    assert_equal 200, last_response.status
    rows = CSV.parse(last_response.body.delete_prefix("﻿"), headers: true)
    rows.select { |r| r['Tên'].start_with?('Cánh') }.map { |r| r['Rộng (mm)'].to_f }.uniq
  end

  def door_widths_of(spec)
    panels = AICabinet::Core::FurnitureFactory.build(spec).panels
    panels.select { |p| p.role.to_s == 'door' }.map { |p| p.size_x.to_f }.uniq
  end

  def sent_spec
    @client.calls.reverse.find { |c| c[0] == 'build_furniture' }[1]['spec']
  end

  def export_csv(extra = {})
    post_json '/api/v1/cut-list/export?format=csv', { 'spec' => SPEC }.merge(extra)
  end

  def test_same_spec_gives_different_doors_in_cut_list_and_build_per_workshop
    export_csv
    assert_equal [597.0], csv_door_widths
    post_json '/api/v1/sketchup/build', 'spec' => SPEC
    assert_equal 200, last_response.status
    assert_equal [597.0], door_widths_of(sent_spec)

    activate(create_workshop_a(4))

    export_csv
    assert_equal [596.0], csv_door_widths
    post_json '/api/v1/sketchup/build', 'spec' => SPEC
    assert_equal 200, last_response.status
    assert_equal 4, sent_spec['production']['door_gap']
    assert_equal [596.0], door_widths_of(sent_spec)
  end

  def test_saved_design_keeps_its_workshop_rules_after_workshop_changes
    a_id = create_workshop_a(4)
    activate(a_id)
    post_json '/api/v1/designs', 'name' => 'Tủ ở xưởng A', 'spec' => SPEC
    assert_equal 201, last_response.status
    design_id = json['design']['id']
    assert_equal 'Xưởng A', json['design']['workshop']['name']

    patch_json "/api/v1/workshops/#{a_id}", 'door_gap' => 5
    assert_equal 200, last_response.status
    assert_equal 5, json['workshop']['door_gap']
    activate(default_workshop_id)

    get "/api/v1/designs/#{design_id}/cut-list?format=json"
    assert_equal 200, last_response.status
    doors = json['cut_list']['rows'].select { |r| r['name'].start_with?('Cánh') }
    assert_equal [596.0], doors.map { |r| r['width'].to_f }.uniq

    export_csv('design_id' => design_id)
    assert_equal [596.0], csv_door_widths

    post_json '/api/v1/sketchup/build', 'spec' => SPEC, 'design_id' => design_id
    assert_equal 200, last_response.status
    assert_equal 4, sent_spec['production']['door_gap']
    assert_equal [596.0], door_widths_of(sent_spec)

    get "/api/v1/designs/#{design_id}"
    assert_equal 'Xưởng A', json['design']['workshop']['name']

    # Không có design_id thì áp xưởng đang dùng (mặc định, khe 3).
    export_csv
    assert_equal [597.0], csv_door_widths
  end
end
