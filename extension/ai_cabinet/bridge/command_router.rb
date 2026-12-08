# frozen_string_literal: true

require_relative 'protocol'
require_relative 'commands'

module AICabinet
  module Bridge
    # Nhận một dòng yêu cầu, kiểm tra token, gọi lệnh, trả một dòng phản hồi.
    # Không bao giờ raise: mọi lỗi thành phản hồi lỗi của giao thức.
    class CommandRouter
      def initialize(token:, model_provider: -> { Sketchup.active_model }, commands: Commands::ALL)
        @token = token
        @model_provider = model_provider
        @commands = commands.each_with_object({}) { |klass, h| h[klass::NAME] = klass.new }
      end

      attr_writer :token

      def command_names
        @commands.keys
      end

      def handle(line)
        id = nil
        request = Protocol.parse_request(line)
        id = request['id']
        unless Protocol.authorized?(@token, request['token'])
          return Protocol.error(id, 'unauthorized', 'Token không khớp')
        end

        command = @commands[request['command']]
        return Protocol.error(id, 'unknown_command', "Lệnh không tồn tại: #{request['command']}") unless command

        Protocol.ok(id, command.call(request['params'], @model_provider.call))
      rescue Protocol::Error => e
        Protocol.error(id, e.code, e.message)
      rescue CommandError => e
        Protocol.error(id, e.code, e.message, e.details)
      rescue StandardError => e
        Protocol.error(id, 'internal_error', "#{e.class}: #{e.message}")
      end
    end
  end
end
