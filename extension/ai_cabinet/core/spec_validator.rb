# frozen_string_literal: true

require_relative 'generators/bed_generator'
require_relative 'generators/desk_generator'
require_relative 'drawer_slide'

module AICabinet
  module Core
    # Kiểm tra FurnitureSpec (đã qua Defaults.apply). Ruby thuần, không phụ
    # thuộc SketchUp, nên dùng chung cho extension, server và test.
    #
    #   errors = SpecValidator.validate(spec)  # => [] nếu hợp lệ
    class SpecValidator
      TYPES = %w[wardrobe kitchen_base kitchen_wall bookshelf shoe_cabinet nightstand desk bed bed_drawers].freeze
      BED_TYPES = %w[bed bed_drawers].freeze
      CABINET_TYPES = (TYPES - BED_TYPES).freeze
      BED_DRAWERS_MIN_FRAME_HEIGHT = 420
      BED_DRAWERS_RANGE = [1, 4].freeze
      DRAWER_LEDGER_CLEARANCE = 10 # đỉnh hộp hộc thấp hơn đáy thanh đỡ tối thiểu (mm)
      DESK_LIMITS = { 'height' => [600, 900], 'depth' => [400, 900] }.freeze
      DESK_MAX_DRAWERS = 2
      MAX_DRAWERS_PER_SECTION = 10 # số hộc kéo tối đa mỗi khoang (mọi loại tủ)
      # Giới hạn độ dài: chặn spec khổng lồ làm route PDF/AI tốn tài nguyên.
      MAX_NOTES = 50
      MAX_NOTE_LENGTH = 500
      MAX_NAME_LENGTH = 120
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
        @errors << "name dài quá #{MAX_NAME_LENGTH} ký tự" if @spec['name'].to_s.length > MAX_NAME_LENGTH
        validate_material(@spec['material'])
        validate_production(@spec['production'])
        validate_notes(@spec['notes'])

        if CABINET_TYPES.include?(type)
          validate_cabinet(@spec['cabinet'])
          validate_desk(@spec['cabinet']) if type == 'desk'
        else
          validate_bed(@spec['bed'])
        end
        @errors.concat(slide_floor_errors) if @errors.empty?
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
          @errors << "production.drawer_slide_length = #{num(len)} phải là bội của #{SLIDE_LENGTH_STEP} mm"
        end
        unless EDGE_BANDING_MODES.include?(prod['edge_banding'])
          @errors << "production.edge_banding '#{prod['edge_banding']}' không hỗ trợ (cho phép: #{EDGE_BANDING_MODES.join(', ')})"
        end
      end

      def validate_notes(notes)
        unless notes.is_a?(Array) && notes.all? { |n| n.is_a?(String) }
          @errors << 'notes phải là mảng chuỗi'
          return
        end
        return @errors << "notes có tối đa #{MAX_NOTES} dòng" if notes.size > MAX_NOTES

        i = notes.index { |n| n.length > MAX_NOTE_LENGTH }
        @errors << "notes[#{i}] dài quá #{MAX_NOTE_LENGTH} ký tự" if i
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
          check_int(path, s, 'drawers', 0, MAX_DRAWERS_PER_SECTION)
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
          # drawers ngoài 0..MAX_DRAWERS_PER_SECTION đã bị check_int báo, không báo thêm lỗi chiều cao.
          if drawers_h > inner_h && s['drawers'].is_a?(Integer) && s['drawers'] <= MAX_DRAWERS_PER_SECTION
            @errors << "cabinet.sections[#{i}]: tổng chiều cao hộc kéo #{drawers_h.round} mm vượt lòng tủ #{inner_h.round} mm"
          end
          free_h = inner_h - drawers_h - s['shelves'].to_i * t
          if s['shelves'].to_i.positive? && free_h / (s['shelves'].to_i + 1) < 80
            @errors << "cabinet.sections[#{i}]: quá nhiều đợt, khoảng cách < 80 mm"
          end
        end
      end

      # Bàn học: đúng 1 khoang, chỉ có hộc treo (0–2), không len chân, không mặt đá.
      def validate_desk(cab)
        return unless cab.is_a?(Hash)

        # Ngoài khoảng chung của cabinet thì check_range đã báo: không báo thêm khoảng của bàn.
        DESK_LIMITS.each do |key, limits|
          value = cab[key]
          next unless value.is_a?(Numeric) && value.between?(*LIMITS.fetch("cabinet.#{key}"))

          check_range('cabinet', key, value, limits)
        end
        if cab['plinth_height'].is_a?(Numeric) && cab['plinth_height'] != 0
          @errors << "cabinet.plinth_height = #{num(cab['plinth_height'])} phải = 0 với bàn học"
        end
        @errors << 'cabinet.countertop phải = false với bàn học (mặt bàn là ván)' unless cab['countertop'] == false
        sections = cab['sections']
        return unless sections.is_a?(Array) && !sections.empty?

        @errors << "cabinet.sections phải có đúng 1 khoang với bàn học (nhận: #{sections.size})" if sections.size != 1
        s = sections[0]
        return unless s.is_a?(Hash)

        %w[shelves doors].each do |k|
          next unless s[k].is_a?(Integer) && s[k] != 0

          @errors << "cabinet.sections[0].#{k} = #{s[k].inspect} phải = 0 với bàn học"
        end
        drawers = s['drawers']
        # drawers > MAX_DRAWERS_PER_SECTION đã bị check_int báo, không báo lần hai.
        if drawers.is_a?(Integer) && drawers > DESK_MAX_DRAWERS && drawers <= MAX_DRAWERS_PER_SECTION
          @errors << "cabinet.sections[0].drawers = #{drawers} nằm ngoài khoảng 0..#{DESK_MAX_DRAWERS} với bàn học"
        end
        validate_desk_drawer_room(cab, s)
      end

      def validate_desk_drawer_room(cab, section)
        drawers = section['drawers']
        return unless drawers.is_a?(Integer) && drawers.positive? && drawers <= DESK_MAX_DRAWERS

        gen = Generators::DeskGenerator
        t = @spec['material']['thickness']
        width = cab['width']
        if width.is_a?(Numeric) && t.is_a?(Numeric) && width < gen.min_width(t)
          @errors << "cabinet.width = #{num(width)} quá hẹp cho bàn có hộc: cần >= #{DrawerSlide.fmt(gen.min_width(t))} mm " \
                     "(2 hông + cột hộc #{gen::DRAWER_COLUMN} + vách treo + chỗ để chân #{gen::MIN_LEG_ROOM})"
        end
        height = cab['height']
        dh = section['drawer_height']
        return unless height.is_a?(Numeric) && t.is_a?(Numeric) && dh.is_a?(Numeric)
        # Chiều cao bàn sai đã có lỗi riêng; tính chỗ để chân lúc này chỉ ra số vô nghĩa.
        return unless height.between?(*DESK_LIMITS['height'])

        total = section['drawers'] * dh
        max = gen.max_drawers_height(height, t)
        return unless total > max

        @errors << "cabinet.sections[0]: tổng chiều cao hộc #{DrawerSlide.fmt(total)} mm vượt #{DrawerSlide.fmt(max)} mm " \
                   "(cần chừa khoảng để chân #{gen::KNEE_CLEARANCE} mm dưới mặt bàn)"
      end

      def validate_bed(bed)
        return @errors << "bed là bắt buộc với type '#{@spec['type']}'" unless bed.is_a?(Hash)

        %w[mattress_width mattress_length frame_height headboard_height footboard_height].each do |k|
          check_range('bed', k, bed[k])
        end
        check_int('bed', bed, 'slat_count', *LIMITS['bed.slat_count'])
        if bed['headboard_height'].to_f < bed['frame_height'].to_f
          @errors << 'bed.headboard_height phải >= bed.frame_height'
        end
        if @spec['type'] == 'bed_drawers'
          validate_bed_drawers(bed)
        elsif bed['drawers'] != 0
          @errors << "bed.drawers = #{bed['drawers'].inspect} phải = 0 với type 'bed' (giường có ngăn kéo dùng type 'bed_drawers')"
        end
      end

      def validate_bed_drawers(bed)
        check_int('bed', bed, 'drawers', *BED_DRAWERS_RANGE)
        fh = bed['frame_height']
        return unless fh.is_a?(Numeric)

        if fh < BED_DRAWERS_MIN_FRAME_HEIGHT
          @errors << "bed.frame_height = #{num(fh)} phải >= #{BED_DRAWERS_MIN_FRAME_HEIGHT} với giường có ngăn kéo"
        end
        gen = Generators::BedGenerator
        if gen.drawer_box_top(fh) > gen.ledger_bottom(fh) - DRAWER_LEDGER_CLEARANCE
          @errors << "bed.frame_height = #{num(fh)}: đỉnh hộp hộc phải thấp hơn đáy thanh đỡ ít nhất #{DRAWER_LEDGER_CLEARANCE} mm"
        end
      end

      # Có hộc kéo thì ray vừa lòng phải >= DrawerSlide::MIN_LENGTH (ray ngắn nhất có bán).
      # Chỉ chạy khi spec không còn lỗi khác: lòng sâu tính từ các số đo đã hợp lệ.
      def slide_floor_errors
        return [] unless DrawerSlide.drawers?(@spec)

        # drawer_slide_length đã hợp lệ (>= MIN_LENGTH), nên ray vừa lòng < MIN_LENGTH
        # đúng khi lòng sâu < MIN_INNER_DEPTH; không gọi DrawerSlide.fit (factory tính một lần).
        need = DrawerSlide::MIN_INNER_DEPTH
        short = need - DrawerSlide.available_depth(@spec)
        return [] unless short.positive?

        fmt = DrawerSlide.method(:fmt)
        head = "ray ngắn nhất #{DrawerSlide::MIN_LENGTH} mm cần lòng sâu"
        if BED_TYPES.include?(@spec['type'])
          mw = @spec['bed']['mattress_width']
          # lòng mỗi bên tăng nửa phần nệm rộng thêm
          return ["bed.mattress_width = #{fmt.call(mw)} quá hẹp cho hộc kéo: #{head} mỗi bên >= #{need} mm " \
                  "(bed.mattress_width >= #{fmt.call(mw + 2 * short)} mm)"]
        end

        depth = @spec['cabinet']['depth']
        mat = @spec['material']
        back = @spec['type'] == 'desk' ? "ván #{fmt.call(mat['thickness'])} mm" : "hậu #{fmt.call(mat['back_thickness'])} mm"
        ["cabinet.depth = #{fmt.call(depth)} quá nông cho hộc kéo: #{head} >= #{need} mm " \
         "(cabinet.depth >= #{fmt.call(depth + short)} mm với #{back})"]
      end

      # Số thực tròn hiển thị như số nguyên (400.0 → 400); số lẻ giữ nguyên (400.5).
      def num(value)
        value.is_a?(Float) && value.finite? && value == value.to_i ? value.to_i : value
      end

      def check_range(prefix, key, value, limits = nil)
        path = "#{prefix}.#{key}"
        min, max = limits || LIMITS.fetch(path.sub(/\[\d+\]/, ''))
        unless value.is_a?(Numeric)
          return @errors << "#{path} phải là số (nhận: #{value.inspect})"
        end
        @errors << "#{path} = #{num(value)} nằm ngoài khoảng #{min}..#{max} mm" if value < min || value > max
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
