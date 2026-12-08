# frozen_string_literal: true

require 'json'

module AICabinet
  module Bridge
    # Giao thức cầu nối: mỗi kết nối TCP gửi MỘT dòng JSON (kết thúc "\n"),
    # nhận lại MỘT dòng JSON rồi đóng.
    #
    #   → {"id": "...", "token": "...", "command": "build_furniture", "params": {...}}
    #   ← {"id": "...", "ok": true, "result": {...}}
    #   ← {"id": "...", "ok": false, "error": {"code": "...", "message": "...", "details": [...]}}
    module Protocol
      class Error < StandardError
        attr_reader :code

        def initialize(code, message)
          super(message)
          @code = code
        end
      end

      module_function

      def parse_request(line)
        data = JSON.parse(line)
        raise Error.new('invalid_request', 'Yêu cầu phải là object JSON') unless data.is_a?(Hash)
        unless data['command'].is_a?(String) && !data['command'].empty?
          raise Error.new('invalid_request', 'Thiếu "command"')
        end

        data['params'] = {} unless data['params'].is_a?(Hash)
        data
      rescue JSON::ParserError => e
        raise Error.new('invalid_json', "JSON không hợp lệ: #{e.message}")
      end

      def ok(id, result)
        JSON.generate('id' => id, 'ok' => true, 'result' => result) + "\n"
      end

      def error(id, code, message, details = nil)
        err = { 'code' => code, 'message' => message }
        err['details'] = details if details
        JSON.generate('id' => id, 'ok' => false, 'error' => err) + "\n"
      end

      # So sánh token trong thời gian không phụ thuộc vị trí ký tự khác nhau.
      # Token kỳ vọng rỗng → luôn từ chối (chưa cấu hình thì không cho điều khiển).
      def authorized?(expected, given)
        return false if expected.nil? || expected.empty? || given.nil?

        a = expected.to_s.bytes
        b = given.to_s.bytes
        return false unless a.size == b.size

        diff = 0
        a.each_index { |i| diff |= a[i] ^ b[i] }
        diff.zero?
      end
    end
  end
end
