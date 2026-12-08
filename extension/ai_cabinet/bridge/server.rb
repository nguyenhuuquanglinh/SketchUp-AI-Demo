# frozen_string_literal: true

require 'socket'
require_relative 'protocol'

module AICabinet
  module Bridge
    # TCP server không chặn, chạy trên luồng chính của SketchUp.
    #
    # Không tự tạo thread hay timer: người dùng gọi #poll định kỳ, ví dụ
    #   UI.start_timer(0.1, true) { server.poll }
    # Mỗi lần poll: nhận kết nối mới, đọc dữ liệu đang có, đủ một dòng thì
    # xử lý ngay (SketchUp API chỉ được gọi từ luồng chính), ghi phản hồi, đóng.
    class Server
      Connection = Struct.new(:socket, :buffer, :opened_at)

      def initialize(router:, port:, host: '127.0.0.1', max_bytes: 1_048_576, idle_timeout: 5.0,
                     clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
        @router = router
        @host = host
        @port = port
        @max_bytes = max_bytes
        @idle_timeout = idle_timeout
        @clock = clock
        @listener = nil
        @connections = []
      end

      def start
        return if running?

        @listener = TCPServer.new(@host, @port)
      end

      def stop
        @connections.each { |c| close_quietly(c.socket) }
        @connections.clear
        close_quietly(@listener) if @listener
        @listener = nil
      end

      def running?
        !@listener.nil?
      end

      def local_address
        @listener.local_address
      end

      def connection_count
        @connections.size
      end

      def poll
        return unless running?

        accept_new
        @connections.dup.each { |conn| service(conn) }
      end

      private

      def accept_new
        loop do
          socket = @listener.accept_nonblock
          @connections << Connection.new(socket, +'', @clock.call)
        end
      rescue IO::WaitReadable, Errno::EINTR
        nil
      end

      def service(conn)
        read_available(conn)
        if (newline = conn.buffer.index("\n"))
          respond(conn, @router.handle(conn.buffer[0...newline]))
        elsif conn.buffer.bytesize > @max_bytes
          respond(conn, Protocol.error(nil, 'invalid_request', "Yêu cầu vượt quá #{@max_bytes} byte"))
        elsif @clock.call - conn.opened_at > @idle_timeout
          drop(conn)
        end
      rescue EOFError, IOError, SystemCallError
        drop(conn)
      end

      def read_available(conn)
        loop do
          conn.buffer << conn.socket.read_nonblock(65_536)
          break if conn.buffer.bytesize > @max_bytes
        end
      rescue IO::WaitReadable
        nil
      end

      def respond(conn, line)
        conn.socket.write(line)
      ensure
        drop(conn)
      end

      def drop(conn)
        close_quietly(conn.socket)
        @connections.delete(conn)
      end

      def close_quietly(io)
        io.close unless io.closed?
      rescue IOError, SystemCallError
        nil
      end
    end
  end
end
