# frozen_string_literal: true

module AIFurniture
  # Cấu hình đọc từ biến môi trường (docker-compose nạp từ .env).
  module Config
    module_function

    def sketchup_host
      ENV.fetch('SKETCHUP_HOST', 'host.docker.internal')
    end

    def sketchup_port
      ENV.fetch('SKETCHUP_PORT', '9876').to_i
    end

    def bridge_token
      ENV.fetch('SKETCHUP_BRIDGE_TOKEN', '')
    end

    def database_url
      key = ENV['RACK_ENV'] == 'test' ? 'TEST_DATABASE_URL' : 'DATABASE_URL'
      ENV.fetch(key, nil)
    end

    def claude_model
      ENV.fetch('CLAUDE_MODEL', 'claude-opus-5-5')
    end

    def claude_effort
      ENV.fetch('CLAUDE_EFFORT', 'medium')
    end
  end
end
