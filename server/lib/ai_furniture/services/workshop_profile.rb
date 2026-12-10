# frozen_string_literal: true

require 'json'

module AIFurniture
  module Services
    # Áp thông số xưởng (vật liệu + khe hở + dán cạnh) lên spec. Hàm thuần, không sửa spec truyền vào.
    # Đây là nơi duy nhất quyết định "áp xưởng đang dùng" hay "giữ bản đã lưu".
    module WorkshopProfile
      PRODUCTION_KEYS = %w[door_gap drawer_slide_gap drawer_slide_length edge_banding].freeze

      module_function

      # Spec chưa lưu: production theo xưởng; vật liệu tìm theo tên, không có thì dùng vật liệu mặc định kèm ghi chú.
      def apply(spec, workshop)
        result = deep_copy(spec)
        result['production'] = PRODUCTION_KEYS.to_h { |k| [k, workshop[k.to_sym]] }

        old_name = requested_material_name(result['material'])
        found = old_name && find_material(workshop, old_name)
        chosen = found || default_material(workshop)
        result['material'] = material_hash(chosen, workshop)
        add_note(result, "Xưởng không có #{old_name}, dùng #{chosen[:name]}") if old_name && !found
        result
      end

      # Thiết kế đã lưu: material + production lấy từ bản lưu, các phần khác theo spec gửi lên.
      def keep_snapshot(spec, saved_spec)
        result = deep_copy(spec)
        result['material'] = deep_copy(saved_spec['material'])
        result['production'] = deep_copy(saved_spec['production'])
        result
      end

      # Thiết kế đã lưu, cho AI: chỉ vật liệu + thông số đã khoá trong bản lưu (cùng dạng một xưởng,
      # đánh dấu locked) — danh sách hiện tại của xưởng không đổi được kết quả nên không đưa cho AI.
      def locked_workshop(saved_spec, workshop)
        material = saved_spec['material'] || {}
        production = saved_spec['production'] || {}
        {
          name: workshop[:name], locked: true,
          materials: [{ name: material['name'], color: material['color'], thickness: material['thickness'],
                        sheet_length: material['sheet_length'], sheet_width: material['sheet_width'],
                        is_default: true, note: '' }],
          back_thickness: material['back_thickness'],
          **PRODUCTION_KEYS.to_h { |k| [k.to_sym, production[k]] }
        }
      end

      def requested_material_name(material)
        name = material.is_a?(Hash) ? material['name'] : nil
        name.is_a?(String) && !name.strip.empty? ? name : nil
      end

      def find_material(workshop, name)
        key = normalize(name)
        workshop[:materials].find { |m| normalize(m[:name]) == key }
      end

      def default_material(workshop)
        workshop[:materials].find { |m| m[:is_default] } || workshop[:materials].first
      end

      def material_hash(material, workshop)
        {
          'name' => material[:name], 'color' => material[:color], 'thickness' => material[:thickness],
          'door_thickness' => material[:thickness], 'back_thickness' => workshop[:back_thickness],
          'sheet_length' => material[:sheet_length], 'sheet_width' => material[:sheet_width]
        }
      end

      def add_note(spec, note)
        notes = spec['notes'].is_a?(Array) ? spec['notes'] : []
        spec['notes'] = notes.include?(note) ? notes : notes + [note]
      end

      def normalize(name)
        name.to_s.strip.downcase
      end

      def deep_copy(value)
        JSON.parse(JSON.generate(value))
      end
    end
  end
end
