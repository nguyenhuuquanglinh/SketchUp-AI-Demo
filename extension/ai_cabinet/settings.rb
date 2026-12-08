# frozen_string_literal: true

module AICabinet
  # Cài đặt kết nối, lưu bằng Sketchup.read_default / write_default.
  module Settings
    SECTION = 'AICabinet'
    DEFAULT_PORT = 9876
    DEFAULT_WEB_URL = 'http://localhost:5173'

    module_function

    def port
      Sketchup.read_default(SECTION, 'bridge_port', DEFAULT_PORT).to_i
    end

    def token
      Sketchup.read_default(SECTION, 'bridge_token', '').to_s
    end

    def web_url
      Sketchup.read_default(SECTION, 'web_url', DEFAULT_WEB_URL).to_s
    end

    # Trả về danh sách lỗi; chỉ lưu khi không có lỗi.
    def update(port:, token:, web_url:)
      port_i = Integer(port.to_s.strip, 10) rescue nil # rubocop:disable Style/RescueModifier
      token_s = token.to_s.strip
      url_s = web_url.to_s.strip

      errors = []
      errors << 'Cổng phải từ 1024 đến 65535' unless port_i && port_i.between?(1024, 65_535)
      errors << 'Token không được rỗng' if token_s.empty?
      errors << 'URL giao diện phải bắt đầu bằng http:// hoặc https://' unless url_s.match?(%r{\Ahttps?://\S+\z})
      return errors unless errors.empty?

      Sketchup.write_default(SECTION, 'bridge_port', port_i)
      Sketchup.write_default(SECTION, 'bridge_token', token_s)
      Sketchup.write_default(SECTION, 'web_url', url_s)
      []
    end
  end
end
