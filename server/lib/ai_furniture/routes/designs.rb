# frozen_string_literal: true

module AIFurniture
  module Routes
    # Thiết kế đã lưu (lịch sử + thư viện mẫu).
    module Designs
      def self.registered(app)
        app.helpers do
          def designs
            @designs ||= Repositories::DesignRepository.new(DB.connection)
          end

          def find_design!(id)
            design = id.to_s.match?(/\A\d+\z/) && designs.find(id.to_i)
            error_json(404, 'Không có thiết kế này') unless design
            design
          end

          def optional_bool(key)
            value = json_body[key]
            return nil if value.nil?
            raise Helpers::BadRequest, "\"#{key}\" phải là true/false" unless [true, false].include?(value)

            value
          end
        end

        app.get '/api/v1/designs' do
          template = { 'true' => true, 'false' => false }[params['template']]
          workshop_id = params['workshop_id']
          numeric = workshop_id.is_a?(String) && workshop_id.match?(/\A\d+\z/)
          raise Helpers::BadRequest, '"workshop_id" phải là số' unless workshop_id.nil? || numeric

          workshop_id = workshop_id&.to_i
          # Thư viện mẫu mặc định chỉ hiện mẫu của xưởng đang dùng.
          workshop_id ||= workshops.active!(count: false)[:id] if template == true
          type = params['type'].to_s.strip
          q = params['q'].to_s.strip
          json(ok: true, designs: designs.list(template: template, workshop_id: workshop_id,
                                               type: type.empty? ? nil : type, q: q.empty? ? nil : q))
        end

        app.post '/api/v1/designs' do
          name = require_param('name', String).strip
          raise Helpers::BadRequest, 'Thiếu "name"' if name.empty?

          workshop = workshops.active!(count: false) # đọc một lần: spec và workshop_id phải cùng một xưởng
          spec = spec_for_request!(require_param('spec', Hash), workshop: workshop).spec
          design = designs.create(name: name, spec: spec, workshop_id: workshop[:id], is_template: optional_bool('is_template') || false,
                                  revision: { source: 'manual' })
          json({ ok: true, design: design }, 201)
        end

        app.get '/api/v1/designs/:id' do
          json(ok: true, design: find_design!(params['id']))
        end

        app.patch '/api/v1/designs/:id' do
          find_design!(params['id'])
          name = json_body['name']
          raise Helpers::BadRequest, '"name" phải là chuỗi' unless name.nil? || name.is_a?(String)

          spec = json_body.key?('spec') ? spec_for_request!(require_param('spec', Hash), params['id']).spec : nil
          design = designs.update(params['id'].to_i, name: name&.strip, spec: spec,
                                                     is_template: optional_bool('is_template'))
          json(ok: true, design: design)
        end

        app.delete '/api/v1/designs/:id' do
          find_design!(params['id'])
          designs.delete(params['id'].to_i)
          status 204
          ''
        end
      end
    end
  end
end
