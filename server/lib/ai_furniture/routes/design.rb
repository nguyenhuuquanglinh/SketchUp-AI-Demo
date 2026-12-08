# frozen_string_literal: true

module AIFurniture
  module Routes
    # POST /api/v1/design: mô tả bằng lời → Claude → spec hợp lệ.
    module Design
      def self.registered(app)
        app.post '/api/v1/design' do
          prompt = json_body['prompt']
          error_json(400, 'Thiếu "prompt"') unless prompt.is_a?(String) && !prompt.strip.empty?

          current = json_body['current_spec']
          current = nil unless current.is_a?(Hash)
          begin
            result = settings.design_service.call(prompt: prompt, current_spec: current)
          rescue Services::DesignService::Error => e
            error_json(502, e.message)
          end
          error_json(422, result[:errors]) unless result[:ok]

          json(ok: true, spec: result[:spec], usage: result[:usage])
        end
      end
    end
  end
end
