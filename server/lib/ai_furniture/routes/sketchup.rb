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

      # Chụp khung nhìn gửi AI (US-9).
      REVIEW_INTERVAL = 10
      REVIEW_TIMEOUT = 60
      REVIEW_MAX_BYTES = 8 * 1024 * 1024
      REVIEW_NOTE_MAX = 500
      REVIEW_STEM = 'anh-chup'
      CAPTURE_STEM = 'khung-nhin'
      PNG_SIGNATURE = "\x89PNG\r\n\x1a\n".b.freeze
      BAD_CAPTURE = 'Cầu nối trả ảnh chụp không hợp lệ'
      AI_NOT_CONFIGURED = 'Chưa cấu hình Claude: điền ANTHROPIC_API_KEY trong .env (hoặc đăng nhập `ant auth login` ' \
                          'và bỏ comment dòng mount ~/.config/anthropic trong docker-compose.yml) rồi `make restart`'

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

        # Chụp khung nhìn SketchUp, gửi ảnh + spec đang mở + ghi chú cho AI → spec đề xuất đã kiểm bằng lõi.
        # Không lưu thiết kế, không dựng: UI cho người dùng "Áp dụng" hay "Bỏ qua".
        app.post '/api/v1/sketchup/review' do
          spec = require_param('spec', Hash)
          note = json_body['note']
          unless note.nil? || (note.is_a?(String) && note.size <= REVIEW_NOTE_MAX)
            error_json(400, "Ghi chú phải là chữ, tối đa #{REVIEW_NOTE_MAX} ký tự")
          end
          design_id = json_body['design_id']
          existing = design_id.nil? ? nil : find_design!(design_id)
          workshop = existing ? nil : workshops.active!(count: false)
          current = spec_for_request!(spec, design_id, workshop: workshop).spec

          service = settings.view_review_service
          error_json(503, AI_NOT_CONFIGURED) unless service.configured?
          ticket = settings.review_limiter.acquire_ticket
          error_json(429, "Vừa hỏi AI xong, đợi #{ticket} giây rồi thử lại") if ticket.is_a?(Integer)

          # Chụp hỏng (cầu nối tắt 503, model trống 409, ảnh quá lớn 413 / lỗi 502…) thì chưa gọi AI:
          # trả lại lượt để người dùng sửa xong thử lại ngay. error_json dừng bằng throw nên dùng ensure.
          image = nil
          begin
            captured = sketchup('capture_view', { 'filename' => Sketchup.export_stem(REVIEW_STEM) },
                                read_timeout: REVIEW_TIMEOUT, max_bytes: REVIEW_MAX_BYTES)
            _filename, image = Sketchup.decode_export(captured, 'png')
            error_json(502, BAD_CAPTURE) unless image&.start_with?(PNG_SIGNATURE)
          ensure
            settings.review_limiter.release(ticket) unless image&.start_with?(PNG_SIGNATURE)
          end

          ai_workshop =
            if existing
              Services::WorkshopProfile.locked_workshop(existing[:spec], workshops.find(existing[:workshop_id]))
            else
              workshop
            end
          begin
            review = service.call(image_png: image, current_spec: current, note: note, workshop: ai_workshop)
          rescue Services::DesignService::Error => e
            error_json(502, e.message)
          end
          proposed = AICabinet::Core::FurnitureFactory.build(profiled_spec(review[:spec], design_id, workshop: workshop))
          error_json(422, ['AI đề xuất spec chưa hợp lệ, chưa áp dụng gì:', *proposed.errors]) unless proposed.ok?

          # current: spec hiện tại sau khi áp xưởng, để UI so sánh cùng dạng với spec đề xuất.
          json(ok: true, explanation: review[:explanation], spec: proposed.spec, current: current,
               image_base64: [image].pack('m0'), usage: review[:usage] || {})
        end

        # Chỉ chụp khung nhìn (US-10, tool capture_view của MCP server): không gọi AI, không lưu ảnh.
        # Body JSON bắt buộc (dù rỗng) để trang web lạ không POST được bằng text/plain.
        app.post '/api/v1/sketchup/capture' do
          json_body
          captured = sketchup('capture_view', { 'filename' => Sketchup.export_stem(CAPTURE_STEM) },
                              read_timeout: REVIEW_TIMEOUT, max_bytes: REVIEW_MAX_BYTES)
          _filename, image = Sketchup.decode_export(captured, 'png')
          error_json(502, BAD_CAPTURE) unless image&.start_with?(PNG_SIGNATURE)

          json(ok: true, format: 'png', bytes: image.bytesize, image_base64: [image].pack('m0'))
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
