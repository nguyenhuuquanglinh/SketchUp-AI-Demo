# frozen_string_literal: true

require 'json'
require 'socket'
require 'securerandom'

module AIFurniture
  module Services
    # Gọi cầu nối TCP trong extension SketchUp (xem extension/ai_cabinet/bridge/protocol.rb).
    #
    #   client.call('build_furniture', { 'spec' => spec })  # => Hash result
    class SketchupClient
      class Unavailable < StandardError; end
      class Unauthorized < StandardError; end

      class CommandError < StandardError
        attr_reader :code, :details

        def initialize(code, message, details = nil)
          super(message)
          @code = code
          @details = details
        end
      end

      # Phản hồi lớn nhất nhận từ cầu nối (file xuất ≤ 20 MiB → base64 ≈ 27 MiB + JSON).
      MAX_RESPONSE_BYTES = 32 * 1024 * 1024

      def initialize(host:, port:, token:, connect_timeout: 2, read_timeout: 60, max_bytes: MAX_RESPONSE_BYTES)
        @host = host
        @max_bytes = max_bytes
        @port = port
        @token = token
        @connect_timeout = connect_timeout
        @read_timeout = read_timeout
      end

      # read_timeout / max_bytes: ghi đè cho riêng lời gọi này (vd ping dùng timeout ngắn,
      # ảnh chụp dùng trần nhỏ hơn file xuất).
      def call(command, params = {}, read_timeout: nil, max_bytes: nil)
        id = SecureRandom.hex(6)
        line = JSON.generate('id' => id, 'token' => @token, 'command' => command, 'params' => params)
        parse(exchange(line + "\n", read_timeout || @read_timeout, max_bytes || @max_bytes))
      end

      private

      def exchange(line, read_timeout, max_bytes)
        socket = Socket.tcp(@host, @port, connect_timeout: @connect_timeout)
        begin
          socket.write(line)
          read_line(socket, read_timeout, max_bytes)
        ensure
          socket.close
        end
      rescue SystemCallError, SocketError, IOError => e
        raise Unavailable, "#{@host}:#{@port} — #{e.message}"
      end

      def read_line(socket, read_timeout, max_bytes)
        buffer = +''
        deadline = monotonic + read_timeout
        until buffer.include?("\n")
          remaining = deadline - monotonic
          raise Unavailable, 'SketchUp không trả lời kịp' if remaining <= 0
          raise Unavailable, 'SketchUp không trả lời kịp' unless socket.wait_readable(remaining)

          chunk = socket.read_nonblock(65_536, exception: false)
          next if chunk == :wait_readable
          raise Unavailable, 'Cầu nối đóng kết nối' if chunk.nil?

          buffer << chunk
          raise CommandError.new('response_too_large', 'Phản hồi từ cầu nối quá lớn') if buffer.bytesize > max_bytes
        end
        buffer
      end

      def parse(line)
        data = JSON.parse(line)
        return data['result'] if data['ok']

        error = data['error'] || {}
        raise Unauthorized, error['message'] if error['code'] == 'unauthorized'

        raise CommandError.new(error['code'], error['message'], error['details'])
      rescue JSON::ParserError
        raise Unavailable, 'Phản hồi từ cầu nối không phải JSON'
      end

      def monotonic
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end
    end
  end
end
