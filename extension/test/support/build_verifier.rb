# frozen_string_literal: true

require_relative 'fake_sketchup'
require_relative '../../ai_cabinet/sketchup/furniture_builder'

module AICabinet
  module Testing
    # So nhật ký lệnh SketchUp (CallLog) với kết quả của FurnitureFactory:
    # dựng lại từng tấm từ log rồi đối chiếu tên, vị trí, kích thước, vật liệu, vai trò.
    module BuildVerifier
      TOLERANCE_MM = 0.5
      FIELDS = %w[x y z size_x size_y size_z].freeze

      Result = Struct.new(:ok, :errors, :panels)

      module_function

      def verify(entries, spec, tolerance_mm: TOLERANCE_MM)
        return Result.new(false, ['Không có lần dựng nào trong nhật ký'], []) if entries.nil? || entries.empty?

        expected = Core::FurnitureFactory.build(spec)
        return Result.new(false, expected.errors.map(&:to_s), []) unless expected.ok?

        panels = rebuild_panels(entries)
        errors = operation_errors(entries) + group_errors(entries) + compare(panels, expected, tolerance_mm)
        Result.new(errors.empty?, errors, panels)
      end

      def operation_errors(entries)
        ops = entries.map { |e| e['op'] }
        starts = ops.count('start_operation')
        commits = ops.count('commit_operation')
        errors = []
        errors << "Cần đúng 1 lần start/commit, có #{starts} start, #{commits} commit" unless starts == 1 && commits == 1
        errors << 'Có abort_operation' if ops.include?('abort_operation')
        errors.concat(outside_undo_errors(ops)) if starts == 1 && commits == 1
        errors
      end

      # Mọi tấm phải nằm trong đúng nhóm (group) duy nhất của món.
      def group_errors(entries)
        group_ids = entries.select { |e| e['op'] == 'add_group' }.map { |e| e['group_id'] }
        errors = group_ids.size == 1 ? [] : ["Cần đúng 1 add_group, có #{group_ids.size}"]
        entries.each do |e|
          next unless e['op'] == 'add_instance' && !group_ids.include?(e['group_id'])

          name = instance_value(entries, 'instance.name=', e['instance'], 'name')
          errors << "#{name}: không nằm trong nhóm của món"
        end
        errors
      end

      # Mọi lời gọi khác phải nằm giữa start_operation và commit_operation.
      def outside_undo_errors(ops)
        first = ops.index('start_operation')
        last = ops.index('commit_operation')
        errors = []
        ops.each_with_index do |op, i|
          next if %w[start_operation commit_operation].include?(op) || (i > first && i < last)

          errors << "Lời gọi #{op} nằm ngoài bước Undo"
        end
        errors
      end

      # Dựng lại danh sách tấm (theo thứ tự add_instance) từ các entry của log.
      def rebuild_panels(entries)
        sizes = definition_sizes(entries)
        offsets = definition_offsets(entries)
        entries.select { |e| e['op'] == 'add_instance' }.map do |inst|
          n = inst['instance']
          size = sizes[inst['definition']] || [nil, nil, nil]
          origin = inst['origin_mm']
          offset = offsets[inst['definition']] || [0.0, 0.0, 0.0]
          {
            'name' => instance_value(entries, 'instance.name=', n, 'name'),
            'role' => role_of(entries, n),
            'x' => origin[0] + offset[0], 'y' => origin[1] + offset[1], 'z' => origin[2] + offset[2],
            'size_x' => size[0], 'size_y' => size[1], 'size_z' => size[2],
            'material' => instance_value(entries, 'instance.material=', n, 'material')
          }
        end
      end

      # Vị trí mặt đáy trong định nghĩa (min x, min y, z): cộng vào vị trí thật của tấm.
      def definition_offsets(entries)
        offsets = {}
        entries.each do |e|
          next unless e['op'] == 'add_face'

          pts = e['points_mm']
          offsets[e['definition']] = [pts.map { |p| p[0] }.min, pts.map { |p| p[1] }.min, pts.first[2]]
        end
        offsets
      end

      def definition_sizes(entries)
        sizes = {}
        entries.each do |e|
          case e['op']
          when 'add_face'
            xs = e['points_mm'].map { |p| p[0] }
            ys = e['points_mm'].map { |p| p[1] }
            sizes[e['definition']] = [xs.max - xs.min, ys.max - ys.min, nil]
          when 'pushpull'
            (sizes[e['definition']] ||= [nil, nil, nil])[2] = e['distance_mm']
          end
        end
        sizes
      end

      def instance_value(entries, op, instance, key)
        entry = entries.find { |e| e['op'] == op && e['instance'] == instance }
        entry && entry[key]
      end

      def role_of(entries, instance)
        entry = entries.find do |e|
          e['op'] == 'set_attribute' && e['key'] == 'role' && e['target'] == "instance:#{instance}"
        end
        entry && entry['value']
      end

      def compare(panels, expected, tolerance)
        errors = []
        counts = Hash.new(0)
        panels.each { |p| counts[p['name']] += 1 }
        counts.each { |name, n| errors << "Tên tấm trùng: #{name}" if n > 1 }

        by_name = {}
        panels.each { |p| by_name[p['name']] ||= p }
        materials = SketchupBridge::Materials.new(Sketchup::Model.new, expected.spec['material'])

        expected.panels.each do |panel|
          actual = by_name[panel.name]
          if actual.nil?
            errors << "Thiếu tấm: #{panel.name}"
            next
          end
          errors.concat(panel_errors(actual, panel, materials, tolerance))
        end
        expected_names = expected.panels.map(&:name)
        (by_name.keys - expected_names).each { |name| errors << "Thừa tấm: #{name}" }
        errors
      end

      def panel_errors(actual, panel, materials, tolerance)
        errors = []
        FIELDS.each do |field|
          want = panel[field.to_sym].to_f
          got = actual[field]
          next if got && (got - want).abs <= tolerance

          errors << "#{panel.name}: lệch #{field} #{got.inspect} ≠ #{want}"
        end
        want_material = materials[panel.material].name
        if actual['material'] != want_material
          errors << "#{panel.name}: vật liệu #{actual['material'].inspect} ≠ #{want_material}"
        end
        if actual['role'] != panel.role.to_s
          errors << "#{panel.name}: vai trò #{actual['role'].inspect} ≠ #{panel.role}"
        end
        errors
      end
    end
  end
end
