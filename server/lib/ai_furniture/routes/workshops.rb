# frozen_string_literal: true

module AIFurniture
  module Routes
    # Xưởng sản xuất: vật liệu, khổ ván, khe hở. Xưởng đang dùng quyết định mặc định của thiết kế mới.
    module Workshops
      NOT_FOUND = 'Không có xưởng này'
      EDITABLE = (Repositories::WorkshopRepository::FIELDS + ['materials']).freeze

      def self.registered(app)
        app.helpers do
          def workshops
            @workshops ||= Repositories::WorkshopRepository.new(DB.connection)
          end

          def find_workshop!(id)
            workshop = id.to_s.match?(/\A\d+\z/) && workshops.find(id.to_i)
            error_json(404, NOT_FOUND) unless workshop
            workshop
          end

          def validated_workshop!(attrs, id: nil)
            others = id ? workshops.names_except(id) : workshops.list.map { |w| w[:name] }
            attrs = attrs.merge('name' => attrs['name'].strip) if attrs['name'].is_a?(String)
            errors = Validators::WorkshopValidator.call(attrs, others: others)
            field_errors_json(errors) unless errors.empty?
            attrs
          end

          # Xưởng hiện có về dạng body API (khoá String) để gộp với trường gửi lên.
          def workshop_attrs(workshop)
            JSON.parse(JSON.generate(workshop)).slice(*EDITABLE)
          end

          # Kiểm tra trước khi xoá; trả move_to (Integer hoặc nil) khi được phép xoá.
          def deletable_move_to!(workshop)
            id = workshop[:id]
            error_json(409, 'Không xoá được xưởng cuối cùng') if workshops.list.size <= 1
            error_json(409, 'Đang dùng xưởng này, hãy chọn xưởng khác trước khi xoá') if workshop[:is_active]

            raw = params['move_to']
            if raw.nil? || raw == ''
              if workshop[:design_count].positive?
                error_json(409, "Xưởng còn #{workshop[:design_count]} thiết kế, hãy chọn xưởng để chuyển sang")
              end
              return nil
            end

            target = raw.is_a?(String) && raw.match?(/\A\d+\z/) ? raw.to_i : nil
            error_json(422, 'Không chuyển thiết kế sang chính xưởng này được') if target == id
            error_json(422, 'Xưởng để chuyển thiết kế sang không có') unless target && workshops.find(target)
            target
          end
        end

        app.get '/api/v1/workshops' do
          json(ok: true, workshops: workshops.list)
        end

        app.get '/api/v1/workshops/active' do
          json(ok: true, workshop: workshops.active!)
        end

        app.post '/api/v1/workshops' do
          attrs = validated_workshop!(json_body.slice(*EDITABLE))
          json({ ok: true, workshop: workshops.create(attrs) }, 201)
        end

        app.patch '/api/v1/workshops/:id' do
          workshop = find_workshop!(params['id'])
          attrs = validated_workshop!(workshop_attrs(workshop).merge(json_body.slice(*EDITABLE)), id: workshop[:id])
          json(ok: true, workshop: workshops.update(workshop[:id], attrs))
        end

        app.post '/api/v1/workshops/:id/activate' do
          workshop = find_workshop!(params['id'])
          json(ok: true, workshop: workshops.activate(workshop[:id]))
        end

        app.delete '/api/v1/workshops/:id' do
          workshop = find_workshop!(params['id'])
          workshops.delete(workshop[:id], move_to: deletable_move_to!(workshop))
          status 204
          ''
        end
      end
    end
  end
end
