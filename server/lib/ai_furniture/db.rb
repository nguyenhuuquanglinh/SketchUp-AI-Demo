# frozen_string_literal: true

require 'sequel'
require_relative 'config'

module AIFurniture
  # Kết nối PostgreSQL (Sequel). Tạo lần đầu khi cần.
  module DB
    module_function

    def connection
      @connection ||= begin
        url = Config.database_url
        raise 'Thiếu DATABASE_URL' if url.nil? || url.empty?

        db = Sequel.connect(url, max_connections: 5)
        db.extension :pg_json
        db
      end
    end

    def healthy?
      connection.test_connection
    rescue StandardError
      false
    end
  end
end
