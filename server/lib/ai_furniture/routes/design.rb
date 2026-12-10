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

          # Xưởng cho AI: thiết kế đã lưu → xưởng của thiết kế (vật liệu giữ theo xưởng đó);
          # thiết kế mới → xưởng đang dùng. Đọc một lần: spec và workshop_id cùng một xưởng.
          workshop = existing ? workshops.find(existing[:workshop_id]) : workshops.active!(count: false)
          begin
            result = settings.design_service.call(prompt: prompt, current_spec: current, workshop: workshop)
          rescue Services::DesignService::Error => e
            error_json(502, e.message)
          end
          error_json(422, result[:errors]) unless result[:ok]

          applied = spec_for_request!(result[:spec], design_id, workshop: existing ? nil : workshop).spec
          usage = result[:usage] || {}
          revision = { source: 'ai', prompt: prompt, model: usage[:model],
                       input_tokens: usage[:input_tokens], output_tokens: usage[:output_tokens] }
          design =
            if existing
              designs.update(existing[:id], spec: applied, revision: revision)
            else
              designs.create(name: applied['name'], spec: applied, workshop_id: workshop[:id], revision: revision)
            end
          json(ok: true, spec: applied, usage: usage, design: design)
        end
      end
    end
  end
end
