# frozen_string_literal: true

require 'erb'
require_relative '../db_test_helper'

class DesignsRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  def test_create_invalid_spec_is_422_and_not_saved
    post_json '/api/v1/designs', 'name' => 'X', 'spec' => { 'type' => 'wardrobe', 'cabinet' => { 'width' => 50 } }
    assert_equal 422, last_response.status
    assert_empty repo.list
  end

  def test_create_requires_name
    post_json '/api/v1/designs', 'spec' => { 'type' => 'bed' }
    assert_equal 400, last_response.status
  end

  def test_create_get_patch_delete
    post_json '/api/v1/designs', 'name' => 'Giường 1m6', 'spec' => { 'type' => 'bed' }
    assert_equal 201, last_response.status
    id = json['design']['id']
    assert_equal 1600, json['design']['spec']['bed']['mattress_width'] # spec đã trộn mặc định

    get "/api/v1/designs/#{id}"
    assert_equal 200, last_response.status
    assert_equal 1, json['design']['revisions'].size

    patch_json "/api/v1/designs/#{id}", 'is_template' => true
    assert_equal 200, last_response.status
    assert_equal true, json['design']['is_template']

    get '/api/v1/designs?template=true'
    assert_equal [id], json['designs'].map { |d| d['id'] }

    delete "/api/v1/designs/#{id}"
    assert_equal 204, last_response.status
    get "/api/v1/designs/#{id}"
    assert_equal 404, last_response.status
  end

  def test_get_design_has_workshop_name_and_list_filters_by_workshop
    workshops = AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection)
    base = workshops.active!
    other = workshops.create(JSON.parse(JSON.generate(base)).slice(*AIFurniture::Repositories::WorkshopRepository::FIELDS, 'materials')
                                 .merge('name' => 'Xưởng B'))
    a = repo.create(name: 'A', spec: valid_spec, revision: { source: 'manual' })
    b = repo.create(name: 'B', spec: valid_spec, revision: { source: 'manual' }, workshop_id: other[:id])

    get "/api/v1/designs/#{b[:id]}"
    assert_equal 'Xưởng B', json['design']['workshop']['name']
    assert_equal other[:id], json['design']['workshop_id']

    get "/api/v1/designs?workshop_id=#{other[:id]}"
    assert_equal [b[:id]], json['designs'].map { |d| d['id'] }
    get "/api/v1/designs?workshop_id=#{base[:id]}"
    assert_equal [a[:id]], json['designs'].map { |d| d['id'] }
    get '/api/v1/designs?workshop_id=abc'
    assert_equal 400, last_response.status
  end

  def test_patching_workshop_does_not_change_saved_design_spec
    post_json '/api/v1/designs', 'name' => 'Tủ', 'spec' => { 'type' => 'wardrobe' }
    id = json['design']['id']
    before = json['design']['spec']
    workshop_id = json['design']['workshop_id']
    patch_json "/api/v1/workshops/#{workshop_id}", 'door_gap' => 7
    assert_equal 200, last_response.status
    get "/api/v1/designs/#{id}"
    assert_equal before, json['design']['spec']
    assert_equal 3, json['design']['spec']['production']['door_gap']
  end

  def test_patch_design_does_not_change_workshop
    design = repo.create(name: 'A', spec: valid_spec, revision: { source: 'manual' })
    patch_json "/api/v1/designs/#{design[:id]}", 'name' => 'B', 'workshop_id' => 999
    assert_equal design[:workshop_id], json['design']['workshop_id']
  end

  def test_patch_invalid_spec_is_422
    design = repo.create(name: 'A', spec: valid_spec, revision: { source: 'manual' })
    patch_json "/api/v1/designs/#{design[:id]}", 'spec' => { 'type' => 'sofa' }
    assert_equal 422, last_response.status
  end

  def test_get_missing_is_404
    get '/api/v1/designs/999999'
    assert_equal 404, last_response.status
  end

  def test_non_numeric_id_is_404
    get '/api/v1/designs/abc'
    assert_equal 404, last_response.status
  end

  def test_ai_design_without_design_id_creates_design_with_ai_revision
    use_design_service(TestDoubles::FakeDesignService.new(
                         ok: true, spec: valid_spec('bed'), errors: [],
                         usage: { model: 'claude-opus-5-5', input_tokens: 120, output_tokens: 30 }
                       ))
    post_json '/api/v1/design', 'prompt' => 'giường đôi'
    assert_equal 200, last_response.status
    id = json['design']['id']
    revision = repo.find(id)[:revisions].first
    assert_equal 'ai', revision[:source]
    assert_equal 'giường đôi', revision[:prompt]
    assert_equal 'claude-opus-5-5', revision[:model]
    assert_equal 120, revision[:input_tokens]
  end

  def test_ai_design_with_design_id_appends_revision
    design = repo.create(name: 'A', spec: valid_spec('bed'), revision: { source: 'manual' })
    new_spec = valid_spec('bed')
    new_spec['bed']['mattress_width'] = 1800
    service = TestDoubles::FakeDesignService.new(
      ok: true, spec: new_spec, errors: [], usage: { model: 'm', input_tokens: 1, output_tokens: 1 }
    )
    use_design_service(service)
    post_json '/api/v1/design', 'prompt' => 'rộng 1m8', 'design_id' => design[:id]
    assert_equal design[:id], json['design']['id']
    assert_equal 2, repo.find(design[:id])[:revisions].size
    assert_equal 'bed', service.calls.first[:current_spec]['type'] # gửi spec hiện tại cho AI
  end

  def test_ai_design_with_missing_design_id_is_404
    use_design_service(TestDoubles::FakeDesignService.new(ok: true, spec: valid_spec, errors: [], usage: {}))
    post_json '/api/v1/design', 'prompt' => 'x', 'design_id' => 999_999
    assert_equal 404, last_response.status
  end

  # I3: sửa tay chưa lưu không được mất khi nhắn tiếp cho AI.
  def test_ai_design_with_design_id_uses_valid_body_current_spec
    design = repo.create(name: 'A', spec: valid_spec('bed'), revision: { source: 'manual' })
    edited = valid_spec('bed')
    edited['bed']['mattress_width'] = 1400
    service = TestDoubles::FakeDesignService.new(ok: true, spec: edited, errors: [], usage: {})
    use_design_service(service)
    post_json '/api/v1/design', 'prompt' => 'thêm nệm', 'design_id' => design[:id], 'current_spec' => edited
    assert_equal 1400, service.calls.first[:current_spec]['bed']['mattress_width']
  end

  def test_ai_design_with_design_id_falls_back_to_stored_spec_when_body_spec_invalid
    design = repo.create(name: 'A', spec: valid_spec('bed'), revision: { source: 'manual' })
    service = TestDoubles::FakeDesignService.new(ok: true, spec: valid_spec('bed'), errors: [], usage: {})
    use_design_service(service)
    post_json '/api/v1/design', 'prompt' => 'x', 'design_id' => design[:id],
                                'current_spec' => { 'type' => 'bed', 'bed' => 'abc' }
    assert_equal 1600, service.calls.first[:current_spec]['bed']['mattress_width']
  end

  # M9: thời gian dạng ISO 8601 để Safari/Firefox đọc được.
  def test_timestamps_are_iso8601
    post_json '/api/v1/designs', 'name' => 'G', 'spec' => { 'type' => 'bed' }
    assert_match(/\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?([+-]\d{2}:\d{2}|Z)\z/, json['design']['created_at'])
    assert_match(/T/, json['design']['revisions'].first['created_at'])
  end

  def activate_workshop_a
    post_json '/api/v1/workshops',
              'name' => 'Xưởng A',
              'materials' => [{ 'name' => 'MDF lõi xanh', 'color' => '#DDE5D8', 'thickness' => 17,
                                'sheet_length' => 2440, 'sheet_width' => 1220, 'is_default' => true, 'note' => '' }],
              'back_thickness' => 6, 'door_gap' => 4, 'drawer_slide_gap' => 13,
              'drawer_slide_length' => 350, 'edge_banding' => 'exposed'
    id = json['workshop']['id']
    post "/api/v1/workshops/#{id}/activate"
    id
  end

  def test_create_applies_active_workshop_and_stores_workshop_id
    id = activate_workshop_a
    post_json '/api/v1/designs', 'name' => 'Tủ A', 'spec' => { 'type' => 'wardrobe' }
    assert_equal 201, last_response.status
    assert_equal id, json['design']['workshop_id']
    assert_equal 4, json['design']['spec']['production']['door_gap']
    assert_equal 'MDF lõi xanh', json['design']['spec']['material']['name']
  end

  def test_patch_keeps_spec_as_sent_without_applying_workshop
    design = repo.create(name: 'A', spec: valid_spec, revision: { source: 'manual' })
    activate_workshop_a
    patch_json "/api/v1/designs/#{design[:id]}", 'spec' => design[:spec]
    assert_equal 3, json['design']['spec']['production']['door_gap']
    assert_equal 'MDF thường', json['design']['spec']['material']['name']
  end

  def test_patch_keeps_saved_material_and_production_but_updates_other_fields
    activate_workshop_a
    post_json '/api/v1/designs', 'name' => 'Tủ A', 'spec' => { 'type' => 'wardrobe' }
    id = json['design']['id']
    saved = json['design']['spec']
    sent = Marshal.load(Marshal.dump(saved))
    sent['production']['door_gap'] = 3
    sent['material']['thickness'] = 18
    sent['cabinet']['width'] = saved['cabinet']['width'] + 100
    patch_json "/api/v1/designs/#{id}", 'spec' => sent
    assert_equal 200, last_response.status
    stored = json['design']['spec']
    assert_equal 4, stored['production']['door_gap']
    assert_equal saved['material'], stored['material']
    assert_equal saved['cabinet']['width'] + 100, stored['cabinet']['width']
  end

  def test_list_with_array_workshop_id_is_400
    get '/api/v1/designs?workshop_id[]=1'
    assert_equal 400, last_response.status
    assert_equal ['"workshop_id" phải là số'], json['errors']
  end

  def test_ai_design_without_design_id_follows_active_workshop
    id = activate_workshop_a
    use_design_service(TestDoubles::FakeDesignService.new(ok: true, spec: valid_spec('bed'), errors: [], usage: {}))
    post_json '/api/v1/design', 'prompt' => 'giường'
    assert_equal 200, last_response.status
    assert_equal 4, json['spec']['production']['door_gap']
    assert_equal id, json['design']['workshop_id']
    assert_equal 4, json['design']['spec']['production']['door_gap']
  end

  def test_ai_design_with_design_id_keeps_saved_snapshot
    design = repo.create(name: 'A', spec: valid_spec('bed'), revision: { source: 'manual' })
    activate_workshop_a
    use_design_service(TestDoubles::FakeDesignService.new(ok: true, spec: valid_spec('bed'), errors: [], usage: {}))
    post_json '/api/v1/design', 'prompt' => 'x', 'design_id' => design[:id]
    assert_equal 3, json['spec']['production']['door_gap']
    assert_equal design[:workshop_id], json['design']['workshop_id']
  end
  def test_ai_design_gets_active_workshop_for_new_design
    activate_workshop_a
    service = TestDoubles::FakeDesignService.new(ok: true, spec: valid_spec, errors: [], usage: {})
    use_design_service(service)
    post_json '/api/v1/design', 'prompt' => 'tủ áo'
    assert_equal 200, last_response.status
    assert_equal 'Xưởng A', service.calls.first[:workshop][:name]
    assert_equal ['MDF lõi xanh'], service.calls.first[:workshop][:materials].map { |m| m[:name] }
  end

  def test_ai_design_with_design_id_gets_the_designs_workshop
    activate_workshop_a
    post_json '/api/v1/designs', 'name' => 'Ở A', 'spec' => valid_spec
    design_id = json['design']['id']
    post "/api/v1/workshops/#{workshops_repo.list.find { |w| w[:name] == 'Xưởng mặc định' }[:id]}/activate"
    service = TestDoubles::FakeDesignService.new(ok: true, spec: valid_spec, errors: [], usage: {})
    use_design_service(service)
    post_json '/api/v1/design', 'prompt' => 'thêm đợt', 'design_id' => design_id
    assert_equal 200, last_response.status
    assert_equal 'Xưởng A', service.calls.first[:workshop][:name]
    assert service.calls.first[:workshop][:locked]
  end

  # Thiết kế đã lưu giữ vật liệu + thông số lúc tạo: AI chỉ thấy bản đã khoá, không thấy danh sách hiện tại
  # của xưởng (nếu không AI có thể đổi vật liệu / ghi chú "dùng Y" mà server lại trả về vật liệu cũ).
  def test_ai_on_saved_design_sees_locked_material_and_settings
    id = activate_workshop_a
    post_json '/api/v1/designs', 'name' => 'Ở A', 'spec' => valid_spec
    design_id = json['design']['id']
    patch_json "/api/v1/workshops/#{id}", 'door_gap' => 6,
               'materials' => [{ 'name' => 'MDF lõi xanh', 'color' => '#DDE5D8', 'thickness' => 17,
                                 'sheet_length' => 2440, 'sheet_width' => 1220, 'is_default' => false, 'note' => '' },
                               { 'name' => 'Gỗ sồi', 'color' => '#C8A165', 'thickness' => 18,
                                 'sheet_length' => 2440, 'sheet_width' => 1220, 'is_default' => true, 'note' => '' }]
    assert_equal 200, last_response.status
    service = TestDoubles::FakeDesignService.new(ok: true, spec: valid_spec, errors: [], usage: {})
    use_design_service(service)
    post_json '/api/v1/design', 'prompt' => 'đổi sang gỗ sồi', 'design_id' => design_id
    assert_equal 200, last_response.status
    seen = service.calls.first[:workshop]
    assert seen[:locked]
    assert_equal 'Xưởng A', seen[:name]
    assert_equal ['MDF lõi xanh'], seen[:materials].map { |m| m[:name] }
    assert_in_delta 4.0, seen[:door_gap]
  end

  # AS-2.6: AI tự nói "xưởng không có X, dùng Y"; route giữ nguyên câu đó, không thêm câu thừa.
  def test_ai_note_about_missing_material_is_kept_once
    spec = valid_spec
    spec['material'] = spec['material'].merge('name' => 'MDF thường')
    spec['notes'] = ['Xưởng không có gỗ sồi, dùng MDF thường']
    use_design_service(TestDoubles::FakeDesignService.new(ok: true, spec: spec, errors: [], usage: {}))
    post_json '/api/v1/design', 'prompt' => 'tủ áo gỗ sồi'
    assert_equal 200, last_response.status
    assert_equal ['Xưởng không có gỗ sồi, dùng MDF thường'], json['spec']['notes']
  end

  # AS-2.5: AI chọn vật liệu chống ẩm của xưởng (khác hoa/thường) → khớp, dày theo xưởng, không ghi chú.
  def test_ai_material_choice_matches_workshop_material_case_insensitively
    activate_workshop_a
    spec = valid_spec('kitchen_base')
    spec['material'] = spec['material'].merge('name' => 'mdf LÕI xanh', 'thickness' => 18)
    use_design_service(TestDoubles::FakeDesignService.new(ok: true, spec: spec, errors: [], usage: {}))
    post_json '/api/v1/design', 'prompt' => 'tủ bếp chống ẩm'
    assert_equal 200, last_response.status
    assert_equal 'MDF lõi xanh', json['spec']['material']['name']
    assert_equal 17, json['spec']['material']['thickness']
    assert_empty Array(json['spec']['notes'])
  end

  def workshops_repo
    AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection)
  end

  def second_workshop
    workshops = AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection)
    base = workshops.active!
    workshops.create(JSON.parse(JSON.generate(base)).slice(*AIFurniture::Repositories::WorkshopRepository::FIELDS, 'materials')
                         .merge('name' => 'Xưởng B'))
  end

  def test_list_templates_defaults_to_active_workshop
    other = second_workshop
    a = repo.create(name: 'Mẫu A', spec: valid_spec, revision: { source: 'manual' }, is_template: true)
    b = repo.create(name: 'Mẫu B', spec: valid_spec, revision: { source: 'manual' }, is_template: true, workshop_id: other[:id])

    get '/api/v1/designs?template=true'
    assert_equal [a[:id]], json['designs'].map { |d| d['id'] }
    get "/api/v1/designs?template=true&workshop_id=#{other[:id]}"
    assert_equal [b[:id]], json['designs'].map { |d| d['id'] }
  end

  def test_saved_list_excludes_templates
    plain = repo.create(name: 'Thường', spec: valid_spec, revision: { source: 'manual' })
    repo.create(name: 'Mẫu', spec: valid_spec, revision: { source: 'manual' }, is_template: true)
    get '/api/v1/designs?template=false'
    assert_equal [plain[:id]], json['designs'].map { |d| d['id'] }
  end

  def test_filter_by_type_and_name
    wardrobe = repo.create(name: 'Tủ áo chuẩn', spec: valid_spec, revision: { source: 'manual' }, is_template: true)
    repo.create(name: 'Tủ áo nhỏ', spec: valid_spec('bed'), revision: { source: 'manual' }, is_template: true)
    repo.create(name: 'Kệ', spec: valid_spec, revision: { source: 'manual' }, is_template: true)

    get "/api/v1/designs?template=true&type=wardrobe&q=#{ERB::Util.url_encode(' tủ áo ')}"
    assert_equal [wardrobe[:id]], json['designs'].map { |d| d['id'] }
    get '/api/v1/designs?template=true&q='
    assert_equal 3, json['designs'].size
  end

  def template_in_second_workshop
    other = second_workshop
    spec = valid_spec
    spec['material'] = spec['material'].merge('name' => 'MDF xưởng B')
    [other, repo.create(name: 'Tủ áo chuẩn', spec: spec, revision: { source: 'manual' }, is_template: true, workshop_id: other[:id])]
  end

  def wide_spec
    AICabinet::Core::FurnitureFactory.build('type' => 'wardrobe', 'cabinet' => { 'width' => 2400 }).spec
  end

  def test_ai_on_template_creates_new_design
    other, tpl = template_in_second_workshop
    use_design_service(TestDoubles::FakeDesignService.new(ok: true, spec: wide_spec, errors: [], usage: {}))

    post_json '/api/v1/design', 'prompt' => 'như mẫu này nhưng rộng 2m4', 'design_id' => tpl[:id], 'current_spec' => tpl[:spec]
    assert_equal 200, last_response.status
    made = json['design']
    refute_equal tpl[:id], made['id']
    assert_equal false, made['is_template']
    assert_equal other[:id], made['workshop_id']
    assert_equal 2400, made['spec']['cabinet']['width']
    assert_equal 'MDF xưởng B', made['spec']['material']['name']
    assert_equal 'ai', repo.find(made['id'])[:revisions].first[:source]

    after = repo.find(tpl[:id])
    assert_equal tpl[:spec], after[:spec]
    assert_equal 1, after[:revisions].size
    assert_equal true, after[:is_template]
  end

  def test_ai_on_template_sees_template_locked_workshop
    _other, tpl = template_in_second_workshop
    service = TestDoubles::FakeDesignService.new(ok: true, spec: wide_spec, errors: [], usage: {})
    use_design_service(service)

    post_json '/api/v1/design', 'prompt' => 'thêm 1 cánh', 'design_id' => tpl[:id]
    workshop = service.calls.last[:workshop]
    assert_equal true, workshop[:locked]
    assert_equal ['MDF xưởng B'], workshop[:materials].map { |m| m[:name] }
  end
end
