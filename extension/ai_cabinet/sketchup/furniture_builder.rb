# frozen_string_literal: true

require 'json'
require_relative '../core/furniture_factory'
require_relative 'materials'

module AICabinet
  module SketchupBridge
    # Dựng một món nội thất vào model SketchUp đang mở.
    #
    #   result = FurnitureBuilder.new(Sketchup.active_model).build(spec_hash)
    #
    # - Mỗi tấm ván là 1 ComponentInstance (tên = tên tấm) → dùng được với
    #   các extension làm cut list.
    # - Cả món đồ là 1 Group.
    # - Toàn bộ thao tác gói trong 1 operation → nhấn Undo một lần là xóa hết.
    class FurnitureBuilder
      def initialize(model)
        @model = model
      end

      # Trả về Hash: { ok:, errors:, panel_count:, bounds_mm:, spec: }
      def build(spec, origin_mm = nil)
        result = Core::FurnitureFactory.build(spec)
        return failure(result.errors, result.spec, :invalid_spec) unless result.ok?

        name = result.spec['name']
        @model.start_operation("AI: #{name}", true)
        begin
          group = draw(result, origin_mm || next_free_origin_mm)
          @model.commit_operation
        rescue StandardError => e
          @model.abort_operation
          return failure(["Lỗi SketchUp: #{e.message}"], result.spec, :sketchup_error)
        end

        @model.selection.clear
        @model.selection.add(group)
        {
          ok: true, errors: [], panel_count: result.panels.size,
          persistent_id: group.persistent_id,
          bounds_mm: result.bounds, spec: result.spec,
          panels: result.panels.map(&:to_h)
        }
      end

      private

      # kind: :invalid_spec (spec sai ràng buộc) | :sketchup_error (API SketchUp lỗi khi dựng)
      def failure(errors, spec, kind)
        { ok: false, error_kind: kind, errors: errors, panel_count: 0, spec: spec }
      end

      def draw(result, origin_mm)
        materials = Materials.new(@model, result.spec['material'])
        group = @model.active_entities.add_group
        group.name = result.spec['name']
        group.set_attribute('ai_cabinet', 'spec_json', JSON.generate(result.spec))

        result.panels.each { |panel| add_panel(group.entities, panel, materials) }

        group.transform!(Geom::Transformation.translation(origin_mm.map(&:mm)))
        group
      end

      def add_panel(entities, panel, materials)
        definition = @model.definitions.add(panel.name)
        draw_box(definition.entities, panel.size_x.mm, panel.size_y.mm, panel.size_z.mm)

        position = Geom::Transformation.translation([panel.x.mm, panel.y.mm, panel.z.mm])
        instance = entities.add_instance(definition, position)
        instance.name = panel.name
        instance.material = materials[panel.material]
        instance.set_attribute('ai_cabinet', 'role', panel.role.to_s)
        instance
      end

      # Hộp chữ nhật từ gốc (0,0,0). Mặt đáy nằm trên mặt phẳng z = 0 nên
      # SketchUp cho pháp tuyến hướng xuống → đảo lại trước khi pushpull.
      def draw_box(entities, sx, sy, sz)
        face = entities.add_face([0, 0, 0], [sx, 0, 0], [sx, sy, 0], [0, sy, 0])
        raise 'add_face thất bại' unless face

        face.reverse! if face.normal.z.negative?
        face.pushpull(sz)
      end

      # Đặt món mới bên phải những thứ đã có trong model để không chồng lên nhau.
      def next_free_origin_mm
        bounds = @model.active_entities.to_a
                       .select { |e| e.respond_to?(:bounds) && e.valid? }
                       .map(&:bounds)
        return [0, 0, 0] if bounds.empty?

        max_x = bounds.map { |b| b.max.x.to_mm }.max
        [max_x + 300, 0, 0]
      end
    end
  end
end
