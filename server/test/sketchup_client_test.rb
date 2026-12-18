# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require 'socket'
require_relative '../lib/ai_furniture/services/sketchup_client'

class SketchupClientTest < Minitest::Test
  Client = AIFurniture::Services::SketchupClient

  # TCP server một lần: đọc 1 dòng, trả lời bằng block (nil = im lặng).
  def with_server
    server = TCPServer.new('127.0.0.1', 0)
    received = []
    thread = Thread.new do
      sock = server.accept
      line = sock.gets
      received << JSON.parse(line)
      reply = yield(received.last)
      if reply
        sock.write(JSON.generate(reply) + "\n")
        sock.close
      else
        sleep 1
        sock.close
      end
    rescue IOError, SystemCallError
      nil
    end
    [server.local_address.ip_port, received, thread, server]
  end

  def client(port, **opts)
    Client.new(host: '127.0.0.1', port: port, token: 'tok', **opts)
  end

  def test_returns_result_and_sends_token_and_params
    port, received, thread, server = with_server { |req| { 'id' => req['id'], 'ok' => true, 'result' => { 'pong' => 1 } } }
    result = client(port).call('ping', { 'a' => 1 })
    thread.join
    assert_equal({ 'pong' => 1 }, result)
    assert_equal 'tok', received.first['token']
    assert_equal 'ping', received.first['command']
    assert_equal({ 'a' => 1 }, received.first['params'])
  ensure
    server&.close
  end

  def test_unauthorized_raises
    port, _r, thread, server = with_server do |req|
      { 'id' => req['id'], 'ok' => false, 'error' => { 'code' => 'unauthorized', 'message' => 'x' } }
    end
    assert_raises(Client::Unauthorized) { client(port).call('ping') }
    thread.join
  ensure
    server&.close
  end

  def test_command_error_carries_code_and_details
    port, _r, thread, server = with_server do |req|
      { 'id' => req['id'], 'ok' => false,
        'error' => { 'code' => 'invalid_spec', 'message' => 'Spec sai', 'details' => ['a'] } }
    end
    error = assert_raises(Client::CommandError) { client(port).call('build_furniture') }
    assert_equal 'invalid_spec', error.code
    assert_equal ['a'], error.details
    thread.join
  ensure
    server&.close
  end

  def test_nobody_listening_is_unavailable
    port = TCPServer.open('127.0.0.1', 0) { |s| s.local_address.ip_port } # cổng vừa đóng
    assert_raises(Client::Unavailable) { client(port).call('ping') }
  end

  def test_silent_server_times_out_as_unavailable
    port, _r, thread, server = with_server { nil }
    assert_raises(Client::Unavailable) { client(port, read_timeout: 0.2).call('ping') }
    thread.join
  ensure
    server&.close
  end

  def test_per_call_read_timeout_overrides_default
    server = TCPServer.new('127.0.0.1', 0)
    port = server.addr[1]
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    assert_raises(Client::Unavailable) { client(port, read_timeout: 30).call('ping', {}, read_timeout: 0.2) }
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 5
  ensure
    server&.close
  end
  def test_response_over_max_bytes_is_command_error
    port, _r, thread, server = with_server do |req|
      { 'id' => req['id'], 'ok' => true, 'result' => { 'data' => 'x' * 5000 } }
    end
    error = assert_raises(Client::CommandError) { client(port, max_bytes: 1000).call('export_model') }
    assert_equal 'response_too_large', error.code
    thread.join
  ensure
    server&.close
  end

  def test_per_call_max_bytes_overrides_default
    port, _r, thread, server = with_server do |req|
      { 'id' => req['id'], 'ok' => true, 'result' => { 'data' => 'x' * 5000 } }
    end
    error = assert_raises(Client::CommandError) { client(port).call('capture_view', {}, max_bytes: 1000) }
    assert_equal 'response_too_large', error.code
    thread.join
  ensure
    server&.close
  end

  def test_default_max_bytes_is_32_mib
    assert_equal 32 * 1024 * 1024, Client::MAX_RESPONSE_BYTES
  end
end
