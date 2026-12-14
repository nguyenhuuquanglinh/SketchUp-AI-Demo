# frozen_string_literal: true

module AIFurniture
  module Routes
    # POST /api/v1/design: mô tả bằng lời → Claude → spec hợp lệ, lưu thành
    # thiết kế mới hoặc thêm revision cho thiết kế `design_id`.
    module Design
      def self.registered(app)
        app.post '/api/v1/design' do
          prompt = json_body['prompt']
          error_json(400, 'Thiếu "prompt"') unless prompt.is_a?(String) && !prompt.strip.empty?

          design_id = json_body['design_id']
          existing = design_id.nil? ? nil : find_design!(design_id)
          # Spec trong body là bản UI đang hiển thị (có thể có sửa tay chưa lưu): dùng nếu hợp lệ,
          # không thì lấy spec đã lưu của thiết kế (nếu có).
          body_spec = json_body['current_spec']
          body_spec = nil unless body_spec.is_a?(Hash) && AICabinet::Core::FurnitureFactory.build(body_spec).ok?
          current = body_spec || existing&.dig(:spec)

          # Xưởng cho AI: thiết kế mới → xưởng đang dùng (đọc một lần: spec và workshop_id cùng một xưởng);
          # thiết kế đã lưu → chỉ vật liệu + thông số đã khoá của nó, vì server giữ nguyên bản lưu.
          workshop = existing ? nil : workshops.active!(count: false)
          ai_workshop =
            if existing
              Services::WorkshopProfile.locked_workshop(existing[:spec], workshops.find(existing[:workshop_id]))
            else
              workshop
            end
          begin
            result = settings.design_service.call(prompt: prompt, current_spec: current, workshop: ai_workshop)
          rescue Services::DesignService::Error => e
            error_json(502, e.message)
          end
          error_json(422, result[:errors]) unless result[:ok]

          applied = spec_for_request!(result[:spec], design_id, workshop: workshop).spec
          usage = result[:usage] || {}
          revision = { source: 'ai', prompt: prompt, model: usage[:model],
                       input_tokens: usage[:input_tokens], output_tokens: usage[:output_tokens] }
          # Mẫu không bị sửa: chat trên mẫu tạo thiết kế mới ở xưởng của mẫu (vật liệu đã khoá theo mẫu).
          design =
            if existing && !existing[:is_template]
              designs.update(existing[:id], spec: applied, revision: revision)
            else
              designs.create(name: applied['name'], spec: applied, revision: revision,
                             workshop_id: existing ? existing[:workshop_id] : workshop[:id])
            end
          json(ok: true, spec: applied, usage: usage, design: design)
        end

        # Mô tả + kích thước chỗ đặt → tối đa 3 phương án theo xưởng đang dùng.
        # Không lưu thiết kế, không gửi lệnh dựng: người dùng chọn rồi mới lưu / dựng.
        app.post '/api/v1/design/options' do
          prompt = json_body['prompt']
          error_json(400, 'Thiếu "prompt"') unless prompt.is_a?(String) && !prompt.strip.empty?
          room = Design.room_params(json_body['room'])
          field_errors_json(room[:errors]) unless room[:errors].empty?

          workshop = workshops.active!(count: false)
          begin
            result = settings.design_options_service.call(prompt: prompt, room: room[:room], workshop: workshop)
          rescue Services::DesignService::Error => e
            error_json(502, e.message)
          end
          error_json(422, result[:errors]) unless result[:ok]

          options = result[:options].map do |o|
            { title: o[:title], reason: o[:reason], spec: o[:spec], panels: o[:panels].map(&:to_h),
              bounds_mm: o[:bounds] }
          end
          json(ok: true, options: options, note: result[:note], usage: result[:usage])
        end
      end

      ROOM_FIELDS = {
        wall_length: ['Chiều dài tường', true],
        ceiling_height: ['Chiều cao trần', false],
        max_depth: ['Chiều sâu tối đa', false]
      }.freeze

      # {"wall_length" => 2400, ...} → { room: {wall_length: 2400.0, ...}, errors: {"room.x" => "..."} }
      def self.room_params(raw)
        raw = {} unless raw.is_a?(Hash)
        errors = {}
        room = ROOM_FIELDS.to_h do |key, (label, required)|
          value = raw[key.to_s]
          if value.nil?
            errors["room.#{key}"] = "#{label} là bắt buộc" if required
          elsif !value.is_a?(Numeric) || !value.positive?
            errors["room.#{key}"] = "#{label} phải là số mm lớn hơn 0"
          end
          [key, value.is_a?(Numeric) ? value.to_f : nil]
        end
        { room: room, errors: errors }
      end
    end
  end
end
