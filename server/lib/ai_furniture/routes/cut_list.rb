# frozen_string_literal: true

require 'erb'

module AIFurniture
  module Routes
    # Xuất bảng cắt: từ spec gửi lên, hoặc từ thiết kế đã lưu.
    module CutList
      XLSX_TYPE = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
      FORMATS = { 'csv' => 'text/csv; charset=utf-8', 'xlsx' => XLSX_TYPE }.freeze
      FORMAT_ERROR = 'format phải là csv hoặc xlsx'

      def self.registered(app)
        app.helpers do
          def build_cut_list(spec, design_id: nil, saved: false)
            result = saved ? validated_spec!(spec) : spec_for_request!(spec, design_id)
            [result.spec, AICabinet::Core::CutList.call(result.spec, result.panels),
             AICabinet::Core::Hardware.call(result.spec, result.panels)]
          end

          def send_cut_list(spec, cut_list, hardware, format)
            title = spec['name'].to_s
            body = if format == 'csv'
                     Services::CutListExport.to_csv(cut_list)
                   else
                     Services::CutListExport.to_xlsx(cut_list, title: title, hardware: hardware)
                   end
            content_type FORMATS[format]
            headers 'Content-Disposition' => cut_list_disposition(title, format)
            body
          end

          def cut_list_disposition(title, format)
            safe = title.gsub(%r{["/\\]}, '-')
            safe = 'Thiết kế' if safe.strip.empty?
            encoded = ERB::Util.url_encode("#{safe} - bảng cắt.#{format}")
            %(attachment; filename="bang-cat.#{format}"; filename*=UTF-8''#{encoded})
          end
        end

        app.post '/api/v1/cut-list/export' do
          format = params['format']
          error_json(422, FORMAT_ERROR) unless FORMATS.key?(format)
          spec, cut_list, hardware = build_cut_list(require_param('spec', Hash), design_id: json_body['design_id'])
          send_cut_list(spec, cut_list, hardware, format)
        end

        app.get '/api/v1/designs/:id/cut-list' do
          design = find_design!(params['id'])
          format = params['format'] || 'json'
          error_json(422, FORMAT_ERROR) unless format == 'json' || FORMATS.key?(format)
          spec, cut_list, hardware = build_cut_list(design[:spec], saved: true)
          return json(ok: true, cut_list: cut_list, hardware: hardware) if format == 'json'

          send_cut_list(spec, cut_list, hardware, format)
        end
      end
    end
  end
end
