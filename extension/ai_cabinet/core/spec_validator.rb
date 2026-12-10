# frozen_string_literal: true

module AICabinet
  module Core
    # Kiểm tra FurnitureSpec (đã qua Defaults.apply). Ruby thuần, không phụ
    # thuộc SketchUp, nên dùng chung cho extension, server và test.
    #
    #   errors = SpecValidator.validate(spec)  # => [] nếu hợp lệ
    class SpecValidator
      TYPES = %w[wardrobe kitchen_base kitchen_wall bookshelf bed].freeze
      CABINET_TYPES = (TYPES - ['bed']).freeze
      HEX_COLOR = /\A#[0-9a-fA-F]{6}\z/.freeze

      # [min, max] theo mm
      LIMITS = {
        'material.thickness' => [6, 50],
        'material.back_thickness' => [2, 25],
        'material.door_thickness' => [6, 50],
        'material.sheet_length' => [300, 5000],
        'material.sheet_width' => [300, 2500],
        'production.door_gap' => [0, 10],
        'production.drawer_slide_gap' => [0, 30],
        'production.drawer_slide_length' => [250, 650],
        'cabinet.width' => [150, 6000],
        'cabinet.height' => [150, 3000],
        'cabinet.depth' => [150, 1200],
        'cabinet.plinth_height' => [0, 300],
        'bed.mattress_width' => [700, 2400],
        'bed.mattress_length' => [1600, 2400],
        'bed.frame_height' => [150, 700],
        'bed.headboard_height' => [150, 2000],
        'bed.footboard_height' => [150, 1500],
        'bed.slat_count' => [0, 40]
      }.freeze

      EDGE_BANDING_MODES = %w[exposed].freeze
      SLIDE_LENGTH_STEP = 50

      def self.validate(spec)
        new(spec).validate
      end

      def initialize(spec)
        @spec = spec
        @errors = []
      end

      def validate
        unless @spec.is_a?(Hash)
          return ['spec phải là object JSON']
        end

        type = @spec['type']
        unless TYPES.include?(type)
          @errors << "type '#{type}' không hỗ trợ (cho phép: #{TYPES.join(', ')})"
          return @errors
        end

        @errors << 'name không được rỗng' if @spec['name'].to_s.strip.empty?
        validate_material(@spec['material'])
        validate_production(@spec['production'])
        validate_notes(@spec['notes'])

        if CABINET_TYPES.include?(type)
          validate_cabinet(@spec['cabinet'])
        else
          validate_bed(@spec['bed'])
        end
        @errors
      end

      private

      def validate_material(mat)
        return @errors << 'material là bắt buộc' unless mat.is_a?(Hash)

        @errors << "material.color '#{mat['color']}' phải dạng #RRGGBB" unless HEX_COLOR.match?(mat['color'].to_s)
        %w[thickness back_thickness door_thickness sheet_length sheet_width].each { |k| check_range('material', k, mat[k]) }
        if mat['sheet_length'].is_a?(Numeric) && mat['sheet_width'].is_a?(Numeric) &&
           mat['sheet_width'] > mat['sheet_length']
          @errors << 'material.sheet_width không được lớn hơn material.sheet_length'
        end
      end

      def validate_production(prod)
        return @errors << 'production là bắt buộc' if prod.nil?
        return @errors << 'production phải là object' unless prod.is_a?(Hash)

        %w[door_gap drawer_slide_gap drawer_slide_length].each { |k| check_range('production', k, prod[k]) }
        len = prod['drawer_slide_length']
        if len.is_a?(Numeric) && (len % SLIDE_LENGTH_STEP) != 0
          @errors << "production.drawer_slide_length = #{len} phải là bội của #{SLIDE_LENGTH_STEP} mm"
        end
        unless EDGE_BANDING_MODES.include?(prod['edge_banding'])
          @errors << "production.edge_banding '#{prod['edge_banding']}' không hỗ trợ (cho phép: #{EDGE_BANDING_MODES.join(', ')})"
        end
      end

      def validate_notes(notes)
        return if notes.is_a?(Array) && notes.all? { |n| n.is_a?(String) }

        @errors << 'notes phải là mảng chuỗi'
      end

      def validate_cabinet(cab)
        return @errors << "cabinet là bắt buộc với type '#{@spec['type']}'" unless cab.is_a?(Hash)

        %w[width height depth plinth_height].each { |k| check_range('cabinet', k, cab[k]) }
        return unless @errors.empty?

        t = @spec['material']['thickness'].to_f
        sections = cab['sections']
        unless sections.is_a?(Array) && !sections.empty?
          return @errors << 'cabinet.sections phải có ít nhất 1 khoang'
        end
        return @errors << 'cabinet.sections tối đa 12 khoang' if sections.size > 12

        if cab['plinth_height'].to_f + 2 * t >= cab['height'].to_f
          @errors << 'cabinet.height quá thấp so với len chân và độ dày ván'
        end

        ratio_sum = sections.sum { |s| s['width_ratio'].to_f }
        inner_w = cab['width'].to_f - 2 * t - (sections.size - 1) * t
        sections.each_with_index do |s, i|
          path = "cabinet.sections[#{i}]"
          @errors << "#{path}.width_ratio phải > 0" unless s['width_ratio'].to_f.positive?
          check_int(path, s, 'shelves', 0, 20)
          check_int(path, s, 'doors', 0, 2)
          check_int(path, s, 'drawers', 0, 10)
          check_range(path, 'drawer_height', s['drawer_height'], [60, 600]) if s['drawers'].to_i.positive?
          next unless ratio_sum.positive?

          w = inner_w * s['width_ratio'].to_f / ratio_sum
          @errors << "#{path} quá hẹp (#{w.round} mm < 100 mm)" if w < 100
        end
        validate_section_heights(cab, sections, t)
      end

      def validate_section_heights(cab, sections, t)
        inner_h = cab['height'].to_f - cab['plinth_height'].to_f - 2 * t
        sections.each_with_index do |s, i|
          drawers_h = s['drawers'].to_i * s['drawer_height'].to_f
          if drawers_h > inner_h
            @errors << "cabinet.sections[#{i}]: tổng chiều cao hộc kéo #{drawers_h.round} mm vượt lòng tủ #{inner_h.round} mm"
          end
          free_h = inner_h - drawers_h - s['shelves'].to_i * t
          if s['shelves'].to_i.positive? && free_h / (s['shelves'].to_i + 1) < 80
            @errors << "cabinet.sections[#{i}]: quá nhiều đợt, khoảng cách < 80 mm"
          end
        end
      end

      def validate_bed(bed)
        return @errors << "bed là bắt buộc với type 'bed'" unless bed.is_a?(Hash)

        %w[mattress_width mattress_length frame_height headboard_height footboard_height].each do |k|
          check_range('bed', k, bed[k])
        end
        check_int('bed', bed, 'slat_count', *LIMITS['bed.slat_count'])
        if bed['headboard_height'].to_f < bed['frame_height'].to_f
          @errors << 'bed.headboard_height phải >= bed.frame_height'
        end
      end

      def check_range(prefix, key, value, limits = nil)
        path = "#{prefix}.#{key}"
        min, max = limits || LIMITS.fetch(path.sub(/\[\d+\]/, ''))
        unless value.is_a?(Numeric)
          return @errors << "#{path} phải là số (nhận: #{value.inspect})"
        end
        @errors << "#{path} = #{value} nằm ngoài khoảng #{min}..#{max} mm" if value < min || value > max
      end

      def check_int(prefix, hash, key, min, max)
        value = hash[key]
        unless value.is_a?(Integer)
          return @errors << "#{prefix}.#{key} phải là số nguyên (nhận: #{value.inspect})"
        end
        @errors << "#{prefix}.#{key} = #{value} nằm ngoài khoảng #{min}..#{max}" if value < min || value > max
      end
    end
  end
end
