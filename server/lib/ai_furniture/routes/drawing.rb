# frozen_string_literal: true

require 'erb'

module AIFurniture
  module Routes
    # Bản vẽ 2D PDF (US-11): từ spec gửi lên (áp xưởng như bảng cắt), hoặc từ thiết kế đã lưu.
    module Drawing
      PAPER_ERROR = 'paper phải là a3 hoặc a4'

      def self.registered(app)
        app.helpers do
          def drawing_paper
            paper = params['paper'] || 'a3'
            error_json(422, PAPER_ERROR) unless AIFurniture::Drawing::Layout::PAPER_SIZES.key?(paper)
            paper
          end

          def send_drawing(result, workshop_name:, paper:, name: nil)
            spec = name ? result.spec.merge('name' => name) : result.spec
            body = AIFurniture::Drawing::PdfRenderer.render(
              spec: spec, panels: result.panels,
              cut_list: AICabinet::Core::CutList.call(result.spec, result.panels),
              hardware: AICabinet::Core::Hardware.call(result.spec, result.panels),
              workshop_name: workshop_name, paper: paper
            )
            content_type 'application/pdf'
            headers 'Content-Disposition' => download_disposition(spec['name'].to_s, 'bản vẽ', 'pdf', 'ban-ve')
            body
          end
        end

        app.post '/api/v1/drawing.pdf' do
          paper = drawing_paper
          spec = require_param('spec', Hash)
          design_id = json_body['design_id']
          if design_id.nil?
            workshop = workshops.active!(count: false)
            result = spec_for_request!(spec, workshop: workshop)
            workshop_name = workshop[:name]
          else
            result = spec_for_request!(spec, design_id)
            workshop_name = find_design!(design_id)[:workshop][:name]
          end
          send_drawing(result, workshop_name: workshop_name, paper: paper)
        end

        app.get '/api/v1/designs/:id/drawing.pdf' do
          design = find_design!(params['id'])
          paper = drawing_paper
          send_drawing(validated_spec!(design[:spec]), workshop_name: design[:workshop][:name], paper: paper,
                                                       name: design[:name])
        end
      end
    end
  end
end
