# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require_relative '../ai_cabinet/bridge/protocol'

class BridgeProtocolTest < Minitest::Test
  Protocol = AICabinet::Bridge::Protocol

  def test_invalid_json_raises_invalid_json
    error = assert_raises(Protocol::Error) { Protocol.parse_request('{oops') }
    assert_equal 'invalid_json', error.code
  end

  def test_missing_command_raises_invalid_request
    error = assert_raises(Protocol::Error) { Protocol.parse_request('{"id":"1","token":"t"}') }
    assert_equal 'invalid_request', error.code
  end

  def test_non_object_raises_invalid_request
    error = assert_raises(Protocol::Error) { Protocol.parse_request('[1,2]') }
    assert_equal 'invalid_request', error.code
  end

  def test_parse_defaults_params_to_empty_hash
    request = Protocol.parse_request('{"id":"1","token":"t","command":"ping"}')
    assert_equal 'ping', request['command']
    assert_equal({}, request['params'])
  end

  def test_ok_and_error_are_single_json_lines
    ok = Protocol.ok('1', 'a' => 1)
    err = Protocol.error('2', 'not_found', 'Không thấy')
    [ok, err].each do |line|
      assert line.end_with?("\n")
      assert_equal 1, line.count("\n")
    end
    assert_equal({ 'id' => '1', 'ok' => true, 'result' => { 'a' => 1 } }, JSON.parse(ok))
    parsed = JSON.parse(err)
    assert_equal false, parsed['ok']
    assert_equal 'not_found', parsed['error']['code']
  end

  def test_error_can_carry_details
    parsed = JSON.parse(Protocol.error('3', 'invalid_spec', 'Spec sai', ['a', 'b']))
    assert_equal %w[a b], parsed['error']['details']
  end

  def test_authorized_rejects_empty_expected_token
    refute Protocol.authorized?('', '')
    refute Protocol.authorized?(nil, nil)
  end

  def test_authorized_compares_tokens
    assert Protocol.authorized?('abc', 'abc')
    refute Protocol.authorized?('abc', 'abd')
    refute Protocol.authorized?('abc', 'ab')
    refute Protocol.authorized?('abc', nil)
  end
end
