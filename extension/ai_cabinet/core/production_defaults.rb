# frozen_string_literal: true

module AICabinet
  module Core
    # Mặc định của xưởng: vật liệu, khổ ván, hậu, khe hở và dán cạnh.
    module ProductionDefaults
      MATERIALS = [
        {
          'name' => 'MDF thường', 'color' => '#F2F0EB', 'thickness' => 17,
          'sheet_length' => 2440, 'sheet_width' => 1220, 'note' => '', 'default' => true
        }.freeze,
        {
          'name' => 'MDF lõi xanh', 'color' => '#DDE5D8', 'thickness' => 17,
          'sheet_length' => 2440, 'sheet_width' => 1220, 'note' => 'chống ẩm', 'default' => false
        }.freeze
      ].freeze

      BACK_THICKNESS = 6

      PRODUCTION = {
        'door_gap' => 3,
        'drawer_slide_gap' => 13,
        'drawer_slide_length' => 350,
        'edge_banding' => 'exposed'
      }.freeze

      module_function

      # Hash `material` của spec, dựng từ vật liệu mặc định của xưởng.
      def material
        m = MATERIALS.find { |x| x['default'] } || MATERIALS.first
        {
          'name' => m['name'],
          'color' => m['color'],
          'thickness' => m['thickness'],
          'back_thickness' => BACK_THICKNESS,
          'door_thickness' => m['thickness'],
          'sheet_length' => m['sheet_length'],
          'sheet_width' => m['sheet_width']
        }
      end
    end
  end
end
