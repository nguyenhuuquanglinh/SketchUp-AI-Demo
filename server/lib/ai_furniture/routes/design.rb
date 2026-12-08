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
          current = existing ? existing[:spec] : json_body['current_spec']
          current = nil unless current.is_a?(Hash)

          begin
            result = settings.design_service.call(prompt: prompt, current_spec: current)
          rescue Services::DesignService::Error => e
            error_json(502, e.message)
          end
          error_json(422, result[:errors]) unless result[:ok]

          usage = result[:usage] || {}
          revision = { source: 'ai', prompt: prompt, model: usage[:model],
                       input_tokens: usage[:input_tokens], output_tokens: usage[:output_tokens] }
          design =
            if existing
              designs.update(existing[:id], spec: result[:spec], revision: revision)
            else
              designs.create(name: result[:spec]['name'], spec: result[:spec], revision: revision)
            end
          json(ok: true, spec: result[:spec], usage: usage, design: design)
        end
      end
    end
  end
end
