# frozen_string_literal: true

require_relative 'command_router'
require_relative 'server'
require_relative '../settings'

module AICabinet
  module Bridge
    # Bật / tắt cầu nối và gắn nó vào timer của SketchUp.
    module Controller
      POLL_INTERVAL = 0.1

      module_function

      def running?
        !@server.nil? && @server.running?
      end

      # Trả về nil nếu bật được, hoặc chuỗi lỗi để hiển thị.
      def start
        return 'Cầu nối đang chạy' if running?
        return 'Chưa có token. Vào Extensions → AI Furniture → Cài đặt kết nối…' if Settings.token.empty?

        router = CommandRouter.new(token: Settings.token)
        @server = Server.new(router: router, port: Settings.port)
        @server.start
        @timer = UI.start_timer(POLL_INTERVAL, true) { poll_safely }
        nil
      rescue SystemCallError => e
        @server = nil
        "Không mở được cổng #{Settings.port}: #{e.message}"
      end

      def stop
        UI.stop_timer(@timer) if @timer
        @timer = nil
        @server&.stop
        @server = nil
      end

      def restart
        stop
        start
      end

      def status_text
        if running?
          "Đang chạy ở 127.0.0.1:#{@server.local_address.ip_port}"
        else
          'Đang tắt'
        end
      end

      def poll_safely
        @server&.poll
      rescue StandardError => e
        # Không để lỗi trong timer làm phiền người dùng liên tục; ghi ra Ruby Console.
        puts "AICabinet bridge: #{e.class}: #{e.message}"
      end
    end
  end
end
