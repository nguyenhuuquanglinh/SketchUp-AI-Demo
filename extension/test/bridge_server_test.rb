# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require 'socket'
require_relative '../ai_cabinet/bridge/server'

class BridgeServerTest < Minitest::Test
  # Router giả: trả về "pong" kèm dòng nhận được.
  class EchoRouter
    def handle(line)
      JSON.generate('ok' => true, 'result' => line) + "\n"
    end
  end

  def setup
    @now = 0.0
    @server = AICabinet::Bridge::Server.new(
      router: EchoRouter.new, port: 0, max_bytes: 100, idle_timeout: 5.0, clock: -> { @now }
    )
    @server.start
    @port = @server.local_address.ip_port
  end

  def teardown
    @server.stop
  end

  # Gọi poll nhiều lần cho tới khi điều kiện đúng (tối đa ~1 s).
  def pump_until
    100.times do
      @server.poll
      return if yield

      sleep 0.01
    end
    flunk 'hết thời gian chờ'
  end

  def read_line_nonblock(sock)
    sock.read_nonblock(4096)
  rescue IO::WaitReadable
    nil
  end

  def request(payload)
    sock = TCPSocket.new('127.0.0.1', @port)
    sock.write(payload)
    reply = +''
    pump_until do
      chunk = read_line_nonblock(sock)
      reply << chunk if chunk
      reply.end_with?("\n")
    end
    sock.close
    reply
  end

  def test_roundtrip_one_line
    reply = request("{\"command\":\"ping\"}\n")
    assert_equal '{"command":"ping"}', JSON.parse(reply)['result']
  end

  def test_binds_loopback_only
    assert_equal '127.0.0.1', @server.local_address.ip_address
  end

  def test_idle_client_is_dropped_and_others_served
    idle = TCPSocket.new('127.0.0.1', @port)
    pump_until { @server.connection_count == 1 }

    @now += 6.0
    reply = request("{\"x\":1}\n")
    assert reply.include?('"ok":true')

    closed = false
    pump_until do
      begin
        closed = idle.read_nonblock(1).nil?
      rescue EOFError, Errno::ECONNRESET
        closed = true
      rescue IO::WaitReadable
        closed = false
      end
      closed
    end
    assert closed
    idle.close
  end

  def test_oversized_request_rejected
    reply = request('x' * 200)
    parsed = JSON.parse(reply)
    assert_equal false, parsed['ok']
    assert_equal 'invalid_request', parsed['error']['code']
  end

  def test_stop_closes_listener
    @server.stop
    refute @server.running?
    assert_raises(Errno::ECONNREFUSED) { TCPSocket.new('127.0.0.1', @port) }
  end
end
