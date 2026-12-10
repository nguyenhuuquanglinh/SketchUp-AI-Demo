# frozen_string_literal: true

require_relative '../db_test_helper'

class WorkshopsRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  def workshops
    @workshops ||= AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection)
  end

  def body(name, overrides = {})
    {
      'name' => name,
      'materials' => [{ 'name' => 'MDF lõi xanh', 'color' => '#DDE5D8', 'thickness' => 17, 'sheet_length' => 2440,
                        'sheet_width' => 1220, 'is_default' => true, 'note' => '' }],
      'back_thickness' => 6, 'door_gap' => 4, 'drawer_slide_gap' => 13,
      'drawer_slide_length' => 350, 'edge_banding' => 'exposed'
    }.merge(overrides)
  end

  def create_workshop(name = 'Xưởng A', overrides = {})
    post_json '/api/v1/workshops', body(name, overrides)
    json['workshop']
  end

  def default_id
    workshops.active![:id]
  end

  def design_in(workshop_id)
    repo.create(name: 'Tủ', spec: valid_spec, revision: { source: 'manual' }, workshop_id: workshop_id)
  end

  def test_active_is_default_workshop
    get '/api/v1/workshops/active'
    assert_equal 200, last_response.status
    assert_equal 'Xưởng mặc định', json['workshop']['name']
  end

  def test_create_strips_name
    post_json '/api/v1/workshops', body('  Xưởng B  ')
    assert_equal 201, last_response.status
    assert_equal 'Xưởng B', json['workshop']['name']
  end

  def test_patch_strips_name
    id = create_workshop('Xưởng A')['id']
    patch_json "/api/v1/workshops/#{id}", 'name' => '  Xưởng C '
    assert_equal 'Xưởng C', json['workshop']['name']
  end

  def test_delete_with_array_move_to_is_422
    id = create_workshop['id']
    delete "/api/v1/workshops/#{id}?move_to[]=1"
    assert_equal 422, last_response.status
    assert_equal ['Xưởng để chuyển thiết kế sang không có'], json['errors']
  end

  def test_no_active_workshop_is_409
    AIFurniture::DB.connection[:workshops].update(is_active: false)
    post_json '/api/v1/designs', 'name' => 'X', 'spec' => { 'type' => 'bed' }
    assert_equal 409, last_response.status
    assert_match(/Chưa có xưởng nào đang dùng/, json['errors'].first)
  end

  def test_active_keeps_design_count
    design_in(default_id)
    get '/api/v1/workshops/active'
    assert_equal 1, json['workshop']['design_count']
  end

  def test_list
    get '/api/v1/workshops'
    assert_equal 200, last_response.status
    assert_equal ['Xưởng mặc định'], json['workshops'].map { |w| w['name'] }
  end

  def test_create_leaves_default_workshop_unchanged
    post_json '/api/v1/workshops', body('Xưởng A')
    assert_equal 201, last_response.status
    assert_equal 4, json['workshop']['door_gap']
    assert_equal ['MDF lõi xanh'], json['workshop']['materials'].map { |m| m['name'] }

    get '/api/v1/workshops/active'
    assert_equal 3, json['workshop']['door_gap']
  end

  def test_create_invalid_thickness_is_422_with_field_errors
    material = body('X')['materials'].first.merge('thickness' => 0)
    post_json '/api/v1/workshops', body('Xưởng B', 'materials' => [material])
    assert_equal 422, last_response.status
    assert_equal false, json['ok']
    assert json['errors'].key?('materials[0].thickness')
  end

  def test_create_duplicate_name_is_422
    post_json '/api/v1/workshops', body('Xưởng mặc định')
    assert_equal 422, last_response.status
    assert json['errors'].key?('name')
  end

  def test_create_drops_unknown_material_keys
    material = body('X')['materials'].first.merge('evil' => 'x')
    created = create_workshop('Xưởng A', 'materials' => [material])
    refute created['materials'].first.key?('evil')
    get '/api/v1/workshops'
    refute json['workshops'].flat_map { |w| w['materials'] }.any? { |m| m.key?('evil') }
  end

  def test_activate
    id = create_workshop['id']
    post "/api/v1/workshops/#{id}/activate"
    assert_equal 200, last_response.status
    get '/api/v1/workshops/active'
    assert_equal 'Xưởng A', json['workshop']['name']
  end

  def test_activate_missing_is_404
    post '/api/v1/workshops/999999/activate'
    assert_equal 404, last_response.status
    assert_equal ['Không có xưởng này'], json['errors']
  end

  def test_patch_renames_and_keeps_other_fields
    id = create_workshop['id']
    patch_json "/api/v1/workshops/#{id}", 'name' => 'Xưởng B'
    assert_equal 200, last_response.status
    assert_equal 'Xưởng B', json['workshop']['name']
    assert_equal 4, json['workshop']['door_gap']
  end

  def test_patch_validates_merged_result
    id = create_workshop['id']
    patch_json "/api/v1/workshops/#{id}", 'name' => 'Xưởng mặc định'
    assert_equal 422, last_response.status
    assert json['errors'].key?('name')
    patch_json "/api/v1/workshops/#{id}", 'door_gap' => 'abc'
    assert_equal 422, last_response.status
  end

  def test_patch_same_name_is_ok_and_missing_is_404
    id = create_workshop['id']
    patch_json "/api/v1/workshops/#{id}", 'name' => 'Xưởng A', 'door_gap' => 5
    assert_equal 200, last_response.status
    patch_json '/api/v1/workshops/999999', 'name' => 'Z'
    assert_equal 404, last_response.status
    assert_equal ['Không có xưởng này'], json['errors']
  end

  def test_delete_with_designs_without_move_to_is_409_and_leaves_designs
    id = create_workshop['id']
    design = design_in(id)
    delete "/api/v1/workshops/#{id}"
    assert_equal 409, last_response.status
    assert_equal ['Xưởng còn 1 thiết kế, hãy chọn xưởng để chuyển sang'], json['errors']
    assert_equal id, repo.find(design[:id])[:workshop_id]
    refute_nil workshops.find(id)
  end

  def test_delete_with_move_to_moves_designs
    id = create_workshop['id']
    design = design_in(id)
    delete "/api/v1/workshops/#{id}?move_to=#{default_id}"
    assert_equal 204, last_response.status
    assert_nil workshops.find(id)
    assert_equal default_id, repo.find(design[:id])[:workshop_id]
  end

  def test_delete_without_designs_is_204
    id = create_workshop['id']
    delete "/api/v1/workshops/#{id}"
    assert_equal 204, last_response.status
  end

  def test_delete_last_workshop_is_409
    delete "/api/v1/workshops/#{default_id}"
    assert_equal 409, last_response.status
    assert_equal ['Không xoá được xưởng cuối cùng'], json['errors']
  end

  def test_delete_active_workshop_is_409
    create_workshop
    delete "/api/v1/workshops/#{default_id}"
    assert_equal 409, last_response.status
    assert_equal ['Đang dùng xưởng này, hãy chọn xưởng khác trước khi xoá'], json['errors']
  end

  def test_delete_move_to_self_is_422_and_changes_nothing
    id = create_workshop['id']
    design = design_in(id)
    delete "/api/v1/workshops/#{id}?move_to=#{id}"
    assert_equal 422, last_response.status
    assert_equal id, repo.find(design[:id])[:workshop_id]
  end

  def test_delete_move_to_missing_or_garbage_is_422
    id = create_workshop['id']
    design_in(id)
    delete "/api/v1/workshops/#{id}?move_to=999999"
    assert_equal 422, last_response.status
    delete "/api/v1/workshops/#{id}?move_to=abc"
    assert_equal 422, last_response.status
    refute_nil workshops.find(id)
  end

  def test_delete_missing_is_404
    delete '/api/v1/workshops/999999'
    assert_equal 404, last_response.status
    assert_equal ['Không có xưởng này'], json['errors']
  end
end
