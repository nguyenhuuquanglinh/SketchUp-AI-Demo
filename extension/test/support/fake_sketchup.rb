# frozen_string_literal: true

# Giả lập tối thiểu SketchUp API để chạy thử FurnitureBuilder ngoài SketchUp.
# Chỉ kiểm tra luồng gọi API (đúng tên hàm, đúng thứ tự operation), không
# kiểm tra hình học thật — phần đó cần chạy trong SketchUp (TestUp).

class Numeric
  def mm
    self / 25.4
  end

  def to_mm
    self * 25.4
  end
end

module Geom
  Point = Struct.new(:x, :y, :z)
  Vector = Struct.new(:x, :y, :z)

  class Transformation
    attr_reader :offset

    def self.translation(v)
      new(v.to_a)
    end

    def initialize(offset)
      @offset = offset
    end
  end

  class BoundingBox
    attr_reader :max, :width, :depth, :height

    def initialize(max, size = [0.0, 0.0, 0.0])
      @max = Point.new(*max)
      @width, @depth, @height = size
    end
  end
end

module Sketchup
  def self.version
    '26.0.0'
  end

  # Kho cài đặt giả (SketchUp lưu trong plist / registry).
  def self.defaults_store
    @defaults_store ||= {}
  end

  def self.read_default(section, key, default = nil)
    defaults_store.fetch([section, key], default)
  end

  def self.write_default(section, key, value)
    defaults_store[[section, key]] = value
    true
  end

  class Color
    attr_reader :hex

    def initialize(hex)
      @hex = hex
    end
  end

  class Material
    attr_reader :name
    attr_accessor :color

    def initialize(name)
      @name = name
    end
  end

  class Materials
    def initialize
      @items = {}
    end

    def [](name)
      @items[name]
    end

    def add(name)
      @items[name] = Material.new(name)
    end

    def size
      @items.size
    end
  end

  # Nhật ký các lệnh gọi API, đã đổi inch → mm (làm tròn 3 số) và khoá String
  # để ghi thẳng ra JSON. Đối tượng không có log thì không ghi gì.
  class CallLog
    attr_reader :entries

    def self.mm(inches)
      (inches.to_f * 25.4).round(3)
    end

    # Khoá Symbol → String để ghi thẳng ra JSON.
    def self.stringify(hash)
      hash.each_with_object({}) { |(k, v), h| h[k.to_s] = v }
    end

    def self.point_mm(point)
      point.to_a.map { |v| mm(v) }
    end

    def initialize
      @entries = []
      @instance_count = 0
    end

    def record(op, data = {})
      entry = { 'op' => op }
      data.each { |k, v| entry[k.to_s] = v }
      @entries << entry
      entry
    end

    # Vị trí hiện tại, để lấy phần log phát sinh sau đó bằng #since.
    def mark
      @entries.size
    end

    def since(mark)
      @entries[mark..-1] || []
    end

    # Số thứ tự (từ 1) của component instance kế tiếp trong model.
    def next_instance_index
      @instance_count += 1
    end
  end

  class Face
    attr_reader :normal, :pushed

    def initialize(log = nil, definition_name = nil)
      @log = log
      @definition_name = definition_name
      @normal = Geom::Vector.new(0, 0, -1) # mặt đất: SketchUp cho pháp tuyến hướng xuống
    end

    def reverse!
      @normal = Geom::Vector.new(0, 0, 1)
      @log&.record('face.reverse!', definition: @definition_name)
    end

    def pushpull(distance)
      raise 'pushpull khi pháp tuyến hướng xuống sẽ đùn khối xuống dưới' if @normal.z.negative?

      @pushed = distance
      @log&.record('pushpull', definition: @definition_name, distance_mm: CallLog.mm(distance))
    end
  end

  module Attributes
    # Lớp dùng module này khai báo `attribute_target` (chuỗi ghi vào log) và `@log`.
    def set_attribute(dict, key, value)
      @log&.record('set_attribute', target: attribute_target, dict: dict, key: key, value: value)
      (@attributes ||= {})[[dict, key]] = value
    end

    def get_attribute(dict, key)
      (@attributes || {})[[dict, key]]
    end
  end

  class Entities
    include Enumerable
    attr_reader :items

    # owner: [:definition, tên] hoặc [:group, id] — để ghi đúng khoá vào log.
    def initialize(log = nil, owner = nil)
      @items = []
      @log = log
      @owner = owner
    end

    def each(&block)
      @items.each(&block)
    end

    def add_face(*points)
      raise ArgumentError, 'add_face cần >= 3 điểm' if points.size < 3

      definition_name = @owner && @owner[0] == :definition ? @owner[1] : nil
      face = Face.new(@log, definition_name)
      @items << face
      @log&.record('add_face', definition: definition_name, points_mm: points.map { |p| CallLog.point_mm(p) })
      face
    end

    def add_group
      group = Group.new(@log)
      group.parent = self
      @items << group
      @log&.record('add_group', group_id: group.persistent_id)
      group
    end

    def add_instance(definition, transformation)
      index = @log&.next_instance_index
      group_id = @owner && @owner[0] == :group ? @owner[1] : nil
      instance = ComponentInstance.new(definition, transformation, @log, index, group_id)
      @items << instance
      @log&.record('add_instance', instance: index, definition: definition.name, group_id: group_id,
                                   origin_mm: CallLog.point_mm(transformation.offset))
      instance
    end
  end

  class Group
    include Attributes
    attr_accessor :parent
    attr_reader :name, :entities, :transformation, :persistent_id

    @@next_id = 1000 # rubocop:disable Style/ClassVars

    def initialize(log = nil)
      @log = log
      @persistent_id = (@@next_id += 1)
      @entities = Entities.new(log, [:group, @persistent_id])
      @erased = false
    end

    def name=(value)
      @name = value
      @log&.record('group.name=', group_id: @persistent_id, name: value)
    end

    def attribute_target
      "group:#{@persistent_id}"
    end

    def erase!
      @erased = true
      parent.items.delete(self) if parent
    end

    def deleted?
      @erased
    end

    def transform!(t)
      @transformation = t
      @log&.record('group.transform!', group_id: @persistent_id, origin_mm: CallLog.point_mm(t.offset))
    end

    def valid?
      !@erased
    end

    def bounds
      Geom::BoundingBox.new([100, 0, 0], [40.0, 20.0, 80.0])
    end
  end

  class ComponentDefinition
    attr_reader :name, :entities

    def initialize(name, log = nil)
      @name = name
      @entities = Entities.new(log, [:definition, name])
    end
  end

  class ComponentInstance
    include Attributes
    attr_reader :name, :material, :definition, :transformation

    def initialize(definition, transformation, log = nil, index = nil, group_id = nil)
      @definition = definition
      @transformation = transformation
      @log = log
      @index = index
      @group_id = group_id
    end

    def name=(value)
      @name = value
      @log&.record('instance.name=', instance: @index, name: value)
    end

    def material=(value)
      @material = value
      @log&.record('instance.material=', instance: @index, material: value&.name)
    end

    def attribute_target
      "instance:#{@index}"
    end
  end

  class Definitions
    attr_reader :items

    def initialize(log = nil)
      @items = []
      @log = log
    end

    def add(name)
      d = ComponentDefinition.new(name, @log)
      @items << d
      @log&.record('definitions.add', definition: name)
      d
    end
  end

  class Selection
    attr_reader :items

    def initialize
      @items = []
    end

    def clear
      @items.clear
    end

    def add(entity)
      @items << entity
    end
  end

  # Khung nhìn: write_image ghi một PNG giữ chỗ (chỉ chữ ký PNG + chữ, không phải ảnh thật).
  class View
    def initialize(log)
      @log = log
    end

    def write_image(options)
      File.binwrite(options[:filename], "\x89PNG\r\n\x1a\n(cau noi gia lap)".b)
      @log.record('write_image', options: CallLog.stringify(options))
      true
    end
  end

  class Model
    attr_reader :materials, :definitions, :entities, :selection, :operations, :call_log, :active_path

    def title
      'Untitled'
    end

    def path
      ''
    end

    def initialize
      @call_log = CallLog.new
      @materials = Materials.new
      @definitions = Definitions.new(@call_log)
      # entities: cấp ngoài cùng của model. active_entities: ngữ cảnh đang sửa — bằng entities,
      # trừ khi đang mở sửa bên trong một group (active_path = [group, ...]) như SketchUp thật.
      @entities = Entities.new(@call_log)
      @active_path = nil
      @selection = Selection.new
      @operations = []
      @open = false
    end

    def active_entities
      @active_path && !@active_path.empty? ? @active_path.last.entities : @entities
    end

    # Giả lập bấm đúp vào group để sửa bên trong (Model#active_path= của SketchUp 2020.1+); nil để thoát.
    def active_path=(path)
      @active_path = path
    end

    def start_operation(name, _disable_ui = false)
      raise 'operation lồng nhau' if @open

      @open = true
      @operations << [:start, name]
      @call_log.record('start_operation', name: name)
      true
    end

    def commit_operation
      @open = false
      @operations << [:commit]
      @call_log.record('commit_operation')
      true
    end

    def abort_operation
      @open = false
      @operations << [:abort]
      @call_log.record('abort_operation')
      true
    end

    # .dae: giả lập ghi một file COLLADA giữ chỗ, ghi lại tuỳ chọn.
    def export(path, options = {})
      File.binwrite(path, %(<?xml version="1.0"?><COLLADA><!-- cau noi gia lap --></COLLADA>\n))
      @call_log.record('export', path: path, options: CallLog.stringify(options))
      true
    end

    def active_view
      @active_view ||= View.new(@call_log)
    end

    # Bản sao .skp: giả lập ghi một file giữ chỗ (không phải định dạng SketchUp thật).
    def save_copy(path)
      File.binwrite(path, "FAKE-SKP (cau noi gia lap)\n")
      @call_log.record('save_copy', path: path)
      true
    end
  end
end
