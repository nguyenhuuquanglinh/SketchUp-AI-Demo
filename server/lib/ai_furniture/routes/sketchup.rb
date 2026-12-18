# frozen_string_literal: true

module AIFurniture
  module Routes
    # Chuyển lệnh sang cầu nối trong SketchUp.
    module Sketchup
      EXPORT_TYPES = {
        'skp' => 'application/vnd.sketchup.skp',
        'dae' => 'model/vnd.collada+xml',
        'png' => 'image/png'
      }.freeze
      EXPORT_FORMAT_ERROR = "format phải là một trong: #{EXPORT_TYPES.keys.join(', ')}".freeze
      EXPORT_TIMEOUT = 120
      EXPORT_NAME_MAX = 50
      EXPORT_FALLBACK = 'thiet-ke'
      SAFE_STEM = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/.freeze
      BAD_EXPORT = 'Cầu nối trả file xuất không hợp lệ'

      # "Tủ áo Đông" → "tu-ao-dong": ASCII a-z0-9 và "-", tối đa EXPORT_NAME_MAX ký tự.
      def self.export_slug(name)
        plain = name.to_s.tr('đĐ', 'dD').unicode_normalize(:nfd).gsub(/\p{Mn}/, '')
        slug = plain.downcase.gsub(/[^a-z0-9]+/, '-')[0, EXPORT_NAME_MAX].gsub(/\A-+|-+\z/, '')
        slug.empty? ? EXPORT_FALLBACK : slug
      end

      # Gốc tên file do server sinh (extension kiểm lại bằng cùng quy tắc).
      def self.export_stem(name, now = Time.now)
        "#{export_slug(name)}-#{now.strftime('%Y%m%d-%H%M%S')}"
      end

      # Kết quả của export_model → [tên file, nội dung]; sai thì nil (không tin dữ liệu từ cầu nối).
      def self.decode_export(result, format)
        return nil unless result.is_a?(Hash)

        filename = result['filename']
        # Kiểm cả chuỗi (không dùng File.basename): tên này đi thẳng vào Content-Disposition.
        return nil unless filename.is_a?(String) && filename.end_with?(".#{format}")
        return nil unless SAFE_STEM.match?(filename.delete_suffix(".#{format}"))

        data = result['data_base64'].to_s.unpack1('m0')
        data.bytesize == result['bytes'] ? [filename, data] : nil
      rescue ArgumentError
        nil
      end

      def self.registered(app)
        app.get '/api/v1/sketchup/status' do
          ping = sketchup('ping', {}, read_timeout: Helpers::STATUS_TIMEOUT)
          info = sketchup('model_info', {}, read_timeout: Helpers::STATUS_TIMEOUT)
          json(ok: true, connected: true, version: ping['version'],
               sketchup_version: ping['sketchup_version'], model: info)
        end

        app.post '/api/v1/sketchup/build' do
          result = spec_for_request!(require_param('spec', Hash), json_body['design_id'])
          json(sketchup('build_furniture', { 'spec' => result.spec }).merge('ok' => true))
        end

        # Xuất toàn bộ model đang mở trong SketchUp; tên file theo thiết kế đã lưu (design_id) hoặc name.
        app.post '/api/v1/sketchup/export' do
          format = json_body['format']
          error_json(422, EXPORT_FORMAT_ERROR) unless EXPORT_TYPES.key?(format)
          name = json_body['design_id'].nil? ? json_body['name'] : find_design!(json_body['design_id'])[:name]
          result = sketchup('export_model', { 'format' => format, 'filename' => Sketchup.export_stem(name) },
                            read_timeout: EXPORT_TIMEOUT)
          filename, data = Sketchup.decode_export(result, format)
          error_json(502, BAD_EXPORT) unless filename

          content_type EXPORT_TYPES[format]
          headers 'Content-Disposition' => %(attachment; filename="#{filename}")
          data
        end

        app.get '/api/v1/sketchup/furniture' do
          json(sketchup('list_furniture').merge('ok' => true))
        end

        app.delete '/api/v1/sketchup/furniture/:id' do
          error_json(400, 'id phải là số') unless params['id'].match?(/\A\d+\z/)
          json(sketchup('delete_furniture', { 'persistent_id' => params['id'].to_i }).merge('ok' => true))
        end
      end
    end
  end
end
