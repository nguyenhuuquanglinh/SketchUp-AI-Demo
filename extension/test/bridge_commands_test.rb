# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require_relative 'support/fake_sketchup'
require_relative '../ai_cabinet/bridge/command_router'

class BridgeCommandsTest < Minitest::Test
  TOKEN = 'secret-token'

  def setup
    @model = Sketchup::Model.new
    @router = AICabinet::Bridge::CommandRouter.new(model_provider: -> { @model }, token: TOKEN)
  end

  def call(command, params = {}, token: TOKEN)
    line = JSON.generate('id' => 'r1', 'token' => token, 'command' => command, 'params' => params)
    JSON.parse(@router.handle(line))
  end

  def assert_error(response, code)
    refute response['ok'], response.inspect
    assert_equal code, response['error']['code']
  end

  def test_wrong_token_is_unauthorized
    assert_error call('ping', {}, token: 'nope'), 'unauthorized'
  end

  def test_unknown_command
    assert_error call('format_disk'), 'unknown_command'
  end

  def test_invalid_json_line
    response = JSON.parse(@router.handle('{bad'))
    assert_error response, 'invalid_json'
  end

  def test_response_echoes_request_id
    assert_equal 'r1', call('ping')['id']
  end

  def test_ping_returns_versions
    result = call('ping')['result']
    assert result['version']
    assert_equal '26.0.0', result['sketchup_version']
  end

  def test_build_list_delete_roundtrip
    built = call('build_furniture', { 'spec' => { 'type' => 'wardrobe' } })
    assert built['ok'], built.inspect
    id = built['result']['persistent_id']
    refute_nil id

    items = call('list_furniture')['result']['items']
    assert_equal 1, items.size
    assert_equal 'wardrobe', items.first['type']
    assert_equal id, items.first['persistent_id']
    assert_equal 3, items.first['size_mm'].size

    assert_equal({ 'deleted' => true }, call('delete_furniture', { 'persistent_id' => id })['result'])
    assert_empty call('list_furniture')['result']['items']
    assert_error call('delete_furniture', { 'persistent_id' => id }), 'not_found'
  end

  def test_build_with_invalid_spec_does_not_touch_model
    response = call('build_furniture', { 'spec' => { 'type' => 'wardrobe', 'cabinet' => { 'width' => 50 } } })
    assert_error response, 'invalid_spec'
    assert(response['error']['details'].any? { |e| e.include?('cabinet.width') })
    assert_empty @model.operations
  end

  def test_build_without_spec_is_invalid_params
    assert_error call('build_furniture', {}), 'invalid_params'
  end

  def test_model_info_counts_furniture
    call('build_furniture', { 'spec' => { 'type' => 'bed' } })
    info = call('model_info')['result']
    assert_equal 1, info['furniture_count']
    assert info.key?('title')
    assert info.key?('path')
  end

  # Mac: SketchUp mở nhưng không có cửa sổ model nào → active_model là nil.
  def test_commands_without_open_model_report_no_model
    @model = nil
    %w[model_info list_furniture].each { |c| assert_error call(c), 'no_model' }
    assert_error call('build_furniture', { 'spec' => { 'type' => 'bed' } }), 'no_model'
    assert_error call('delete_furniture', { 'persistent_id' => 1 }), 'no_model'
    assert call('ping')['ok']
  end

  class Boom
    NAME = 'boom'
    def call(_params, _model)
      raise 'nổ'
    end
  end

  def test_command_exception_becomes_internal_error
    router = AICabinet::Bridge::CommandRouter.new(model_provider: -> { @model }, token: TOKEN, commands: [Boom])
    reply = JSON.parse(router.handle(JSON.generate('id' => '1', 'token' => TOKEN, 'command' => 'boom', 'params' => {})))
    assert_equal 'internal_error', reply['error']['code']
  end
end
