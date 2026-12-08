# frozen_string_literal: true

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
end
