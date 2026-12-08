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

  class Face
    attr_reader :normal, :pushed

    def initialize
      @normal = Geom::Vector.new(0, 0, -1) # mặt đất: SketchUp cho pháp tuyến hướng xuống
    end

    def reverse!
      @normal = Geom::Vector.new(0, 0, 1)
    end

    def pushpull(distance)
      raise 'pushpull khi pháp tuyến hướng xuống sẽ đùn khối xuống dưới' if @normal.z.negative?

      @pushed = distance
    end
  end

  module Attributes
    def set_attribute(dict, key, value)
      (@attributes ||= {})[[dict, key]] = value
    end

    def get_attribute(dict, key)
      (@attributes || {})[[dict, key]]
    end
  end

  class Entities
    include Enumerable
    attr_reader :items

    def initialize
      @items = []
    end

    def each(&block)
      @items.each(&block)
    end

    def add_face(*points)
      raise ArgumentError, 'add_face cần >= 3 điểm' if points.size < 3

      face = Face.new
      @items << face
      face
    end

    def add_group
      group = Group.new
      group.parent = self
      @items << group
      group
    end

    def add_instance(definition, transformation)
      instance = ComponentInstance.new(definition, transformation)
      @items << instance
      instance
    end
  end

  class Group
    include Attributes
    attr_accessor :name, :parent
    attr_reader :entities, :transformation, :persistent_id

    @@next_id = 1000 # rubocop:disable Style/ClassVars

    def initialize
      @entities = Entities.new
      @persistent_id = (@@next_id += 1)
      @erased = false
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

    def initialize(name)
      @name = name
      @entities = Entities.new
    end
  end

  class ComponentInstance
    include Attributes
    attr_accessor :name, :material
    attr_reader :definition, :transformation

    def initialize(definition, transformation)
      @definition = definition
      @transformation = transformation
    end
  end

  class Definitions
    attr_reader :items

    def initialize
      @items = []
    end

    def add(name)
      d = ComponentDefinition.new(name)
      @items << d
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

  class Model
    attr_reader :materials, :definitions, :active_entities, :selection, :operations

    def title
      'Untitled'
    end

    def path
      ''
    end

    def initialize
      @materials = Materials.new
      @definitions = Definitions.new
      @active_entities = Entities.new
      @selection = Selection.new
      @operations = []
      @open = false
    end

    def start_operation(name, _disable_ui = false)
      raise 'operation lồng nhau' if @open

      @open = true
      @operations << [:start, name]
      true
    end

    def commit_operation
      @open = false
      @operations << [:commit]
      true
    end

    def abort_operation
      @open = false
      @operations << [:abort]
      true
    end
  end
end
