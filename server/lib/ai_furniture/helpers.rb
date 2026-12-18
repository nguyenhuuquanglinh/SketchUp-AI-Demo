# frozen_string_literal: true

require 'erb'
require 'json'

module AIFurniture
  # Helper dùng chung cho các route.
  module Helpers
    class BadRequest < StandardError; end

    SKETCHUP_UNAVAILABLE = 'SketchUp chưa mở hoặc cầu nối chưa bật'
    SKETCHUP_UNAUTHORIZED = 'Token không khớp: dán SKETCHUP_BRIDGE_TOKEN (trong .env) vào ' \
                            'Extensions → AI Furniture → Cài đặt kết nối'

    # Lệnh ping / trạng thái: SketchUp bận thì báo "chưa kết nối" nhanh, không giữ thread Puma 60 s.
    STATUS_TIMEOUT = 3

    # Body phải là object JSON, gửi với Content-Type: application/json. Bắt buộc
    # Content-Type để trình duyệt phải preflight CORS (backend không trả header CORS),
    # nên trang web lạ không POST được (text/plain) để dựng trong SketchUp / tiêu token Claude.
    def json_body
      @json_body ||= begin
        unless request.media_type == 'application/json'
          raise BadRequest, 'Content-Type phải là application/json'
        end

        data = JSON.parse(request.body.read)
        raise BadRequest, 'Body không phải JSON hợp lệ' unless data.is_a?(Hash)

        data
      rescue JSON::ParserError
        raise BadRequest, 'Body không phải JSON hợp lệ'
      end
    end

    def require_param(name, type)
      value = json_body[name]
      raise BadRequest, "Thiếu \"#{name}\"" unless value.is_a?(type)

      value
    end

    def json(payload, status_code = 200)
      status status_code
      JSON.generate(payload)
    end

    def error_json(status_code, errors)
      halt status_code, JSON.generate(ok: false, errors: Array(errors))
    end

    # Lỗi kiểm tra xưởng: 422 với {tên trường => thông báo}.
    def field_errors_json(errors)
      halt 422, JSON.generate(ok: false, errors: errors)
    end

    # Spec → kết quả lõi; spec sai thì dừng với 422.
    def validated_spec!(spec)
      result = AICabinet::Core::FurnitureFactory.build(spec)
      error_json(422, result.errors) unless result.ok?
      result
    end

    # Spec của request → kết quả lõi. Có `design_id` thì giữ vật liệu + production đã lưu của thiết kế;
    # không thì áp xưởng đang dùng (`workshop:` nếu caller đã đọc sẵn, để cùng một xưởng với workshop_id lưu).
    # Spec sau khi áp mà sai thì 422.
    def spec_for_request!(spec, design_id = nil, workshop: nil)
      validated_spec!(profiled_spec(spec, design_id, workshop: workshop))
    end

    # Spec sau khi áp xưởng (thiết kế mới) hoặc giữ vật liệu + production đã lưu (design_id), chưa kiểm.
    def profiled_spec(spec, design_id = nil, workshop: nil)
      if design_id.nil?
        Services::WorkshopProfile.apply(spec, workshop || workshops.active!(count: false))
      else
        Services::WorkshopProfile.keep_snapshot(spec, find_design!(design_id)[:spec])
      end
    end

    # Content-Disposition tải file: tên ASCII dự phòng + tên UTF-8 "<tiêu đề> - <nhãn>.<đuôi>".
    def download_disposition(title, label, ext, fallback)
      safe = title.gsub(%r{["/\\]}, '-')
      safe = 'Thiết kế' if safe.strip.empty?
      encoded = ERB::Util.url_encode("#{safe} - #{label}.#{ext}")
      %(attachment; filename="#{fallback}.#{ext}"; filename*=UTF-8''#{encoded})
    end

    # Gọi SketchUp, chuyển lỗi cầu nối thành mã HTTP.
    def sketchup(command, params = {}, **opts)
      settings.sketchup_client.call(command, params, **opts)
    rescue Services::SketchupClient::Unavailable
      error_json(503, SKETCHUP_UNAVAILABLE)
    rescue Services::SketchupClient::Unauthorized
      error_json(502, SKETCHUP_UNAUTHORIZED)
    rescue Services::SketchupClient::CommandError => e
      case e.code
      when 'invalid_spec' then error_json(422, e.details || [e.message])
      when 'not_found' then error_json(404, e.message)
      when 'invalid_params' then error_json(400, e.message)
      when 'no_model', 'empty_model' then error_json(409, e.message)
      when 'too_large' then error_json(413, e.message)
      else error_json(502, "SketchUp báo lỗi: #{e.message}")
      end
    end
  end
end
