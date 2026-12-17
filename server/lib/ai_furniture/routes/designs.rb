# frozen_string_literal: true

module AIFurniture
  module Routes
    # Thiết kế đã lưu (lịch sử + thư viện mẫu).
    module Designs
      TEMPLATE_READ_ONLY = 'Mẫu không sửa nội dung được. Dùng mẫu này để tạo thiết kế mới.'
      NOT_A_TEMPLATE = 'Thiết kế này không phải mẫu.'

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
          design = find_design!(params['id'])
          error_json(409, TEMPLATE_READ_ONLY) if design[:is_template] && json_body.key?('spec')
          name = json_body['name']
          raise Helpers::BadRequest, '"name" phải là chuỗi' unless name.nil? || name.is_a?(String)

          spec = json_body.key?('spec') ? spec_for_request!(require_param('spec', Hash), params['id']).spec : nil
          # Đổi tên mẫu: tên trong spec đổi theo (ô "Tên" và thiết kế AI tạo từ mẫu đọc spec.name).
          stripped = name&.strip
          spec = design[:spec].merge('name' => stripped) if design[:is_template] && stripped && !stripped.empty?
          design = designs.update(params['id'].to_i, name: stripped, spec: spec,
                                                     is_template: optional_bool('is_template'))
          json(ok: true, design: design)
        end

        # Lưu thành mẫu: bản sao cùng spec và cùng xưởng; thiết kế gốc giữ nguyên.
        # Tên trong spec theo tên mẫu (UI lưu thiết kế bằng spec.name).
        app.post '/api/v1/designs/:id/template' do
          source = find_design!(params['id'])
          name = require_param('name', String).strip
          raise Helpers::BadRequest, 'Thiếu "name"' if name.empty?

          copy = designs.create(name: name, spec: source[:spec].merge('name' => name), workshop_id: source[:workshop_id], is_template: true,
                                revision: { source: 'manual' })
          json({ ok: true, design: copy }, 201)
        end

        # Dùng mẫu: thiết kế mới (không phải mẫu) ở xưởng của mẫu, giữ vật liệu và thông số đã khoá trong mẫu.
        app.post '/api/v1/designs/:id/use' do
          template = find_design!(params['id'])
          error_json(409, NOT_A_TEMPLATE) unless template[:is_template]
          overrides = json_body['spec_overrides']
          raise Helpers::BadRequest, '"spec_overrides" phải là object' unless overrides.nil? || overrides.is_a?(Hash)
          name = json_body['name']
          raise Helpers::BadRequest, '"name" phải là chuỗi' unless name.nil? || name.is_a?(String)

          name = name.to_s.strip
          name = template[:name] if name.empty?
          spec = AICabinet::Core::Defaults.deep_merge(template[:spec], overrides || {}).merge('name' => name)
          applied = validated_spec!(Services::WorkshopProfile.keep_snapshot(spec, template[:spec])).spec
          design = designs.create(name: name, spec: applied,
                                  workshop_id: template[:workshop_id], revision: { source: 'manual' })
          json({ ok: true, design: design }, 201)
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
