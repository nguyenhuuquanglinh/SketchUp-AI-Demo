# frozen_string_literal: true

require 'minitest/autorun'
require_relative 'support/build_verifier'

class BuildVerifierTest < Minitest::Test
  Verifier = AICabinet::Testing::BuildVerifier
  SPEC = { 'type' => 'wardrobe' }.freeze

  def built_entries(spec = SPEC)
    model = Sketchup::Model.new
    result = AICabinet::SketchupBridge::FurnitureBuilder.new(model).build(spec)
    assert result[:ok], result[:errors].inspect
    model.call_log.entries
  end

  def instance_number(entries, name)
    entries.find { |e| e['op'] == 'instance.name=' && e['name'] == name }['instance']
  end

  def add_instance_of(entries, name)
    n = instance_number(entries, name)
    entries.find { |e| e['op'] == 'add_instance' && e['instance'] == n }
  end

  def test_matching_build_passes
    result = Verifier.verify(built_entries, SPEC)
    assert result.ok, result.errors.inspect
    assert_equal [], result.errors
    assert_equal AICabinet::Core::FurnitureFactory.build(SPEC).panels.size, result.panels.size
    assert_equal %w[name role x y z size_x size_y size_z material], result.panels.first.keys
  end

  def test_shifted_panel_fails
    entries = built_entries
    add_instance_of(entries, 'Hông phải')['origin_mm'][0] += 1.0
    result = Verifier.verify(entries, SPEC)
    refute result.ok
    assert(result.errors.any? { |e| e.include?('Hông phải') && e.include?('x') }, result.errors.inspect)
  end

  def test_within_tolerance_passes
    entries = built_entries
    add_instance_of(entries, 'Hông phải')['origin_mm'][0] += 0.4
    assert Verifier.verify(entries, SPEC).ok
  end

  def test_missing_panel_fails
    entries = built_entries
    entries.delete(add_instance_of(entries, 'Nóc'))
    assert_includes Verifier.verify(entries, SPEC).errors, 'Thiếu tấm: Nóc'
  end

  def test_extra_panel_fails
    entries = built_entries
    template = add_instance_of(entries, 'Nóc')
    entries.insert(-2, template.merge('instance' => 999),
                   { 'op' => 'instance.name=', 'instance' => 999, 'name' => 'Tấm lạ' })
    assert_includes Verifier.verify(entries, SPEC).errors, 'Thừa tấm: Tấm lạ'
  end

  def test_wrong_material_fails
    entries = built_entries
    n = instance_number(entries, 'Hậu')
    entries.find { |e| e['op'] == 'instance.material=' && e['instance'] == n }['material'] = 'AI - X'
    assert(Verifier.verify(entries, SPEC).errors.any? { |e| e.include?('Hậu: vật liệu') })
  end

  def test_wrong_role_fails
    entries = built_entries
    n = instance_number(entries, 'Hậu')
    entries.find { |e| e['op'] == 'set_attribute' && e['key'] == 'role' && e['target'] == "instance:#{n}" }['value'] = 'x'
    assert(Verifier.verify(entries, SPEC).errors.any? { |e| e.include?('Hậu: vai trò') })
  end

  def test_wrong_size_fails
    entries = built_entries
    n = instance_number(entries, 'Hậu')
    defn = add_instance_of(entries, 'Hậu')['definition']
    entries.find { |e| e['op'] == 'pushpull' && e['definition'] == defn }['distance_mm'] += 5
    assert(Verifier.verify(entries, SPEC).errors.any? { |e| e.include?('Hậu: lệch size_') }, n.to_s)
  end

  def test_duplicate_names_reported
    entries = built_entries
    dup = add_instance_of(entries, 'Đáy')
    entries.insert(entries.index(dup), dup.dup)
    assert(Verifier.verify(entries, SPEC).errors.include?('Tên tấm trùng: Đáy'))
  end

  def test_requires_single_start_commit
    entries = built_entries
    no_commit = entries.reject { |e| e['op'] == 'commit_operation' }
    assert(Verifier.verify(no_commit, SPEC).errors.any? { |e| e.include?('start/commit') })
    aborted = entries + [{ 'op' => 'abort_operation' }]
    assert(Verifier.verify(aborted, SPEC).errors.any? { |e| e.include?('abort') })
  end

  def test_call_before_start_operation_fails
    entries = built_entries
    group = entries.find { |e| e['op'] == 'add_group' }
    entries.delete(group)
    entries.insert(0, group)
    assert(Verifier.verify(entries, SPEC).errors.any? { |e| e.include?('add_group') && e.include?('ngoài bước Undo') })
  end

  def test_call_after_commit_fails
    entries = built_entries
    entries << { 'op' => 'group.transform!', 'group_id' => 1001, 'origin_mm' => [0, 0, 0] }
    assert(Verifier.verify(entries, SPEC).errors.any? { |e| e.include?('group.transform!') && e.include?('ngoài bước Undo') })
  end

  def test_face_offset_in_x_reported
    entries = built_entries
    defn = add_instance_of(entries, 'Hông phải')['definition']
    entries.find { |e| e['op'] == 'add_face' && e['definition'] == defn }['points_mm'].each { |pt| pt[0] += 5.0 }
    assert(Verifier.verify(entries, SPEC).errors.any? { |e| e.include?('Hông phải') && e.include?('lệch x') })
  end

  def test_face_offset_in_z_reported
    entries = built_entries
    defn = add_instance_of(entries, 'Hông phải')['definition']
    entries.find { |e| e['op'] == 'add_face' && e['definition'] == defn }['points_mm'].each { |pt| pt[2] += 5.0 }
    assert(Verifier.verify(entries, SPEC).errors.any? { |e| e.include?('Hông phải') && e.include?('lệch z') })
  end

  def test_instance_outside_group_fails
    entries = built_entries
    add_instance_of(entries, 'Nóc')['group_id'] = 4242
    assert(Verifier.verify(entries, SPEC).errors.any? { |e| e.include?('Nóc: không nằm trong nhóm của món') })
  end

  def test_invalid_spec_reports_factory_errors
    result = Verifier.verify(built_entries, { 'type' => 'khong_co' })
    refute result.ok
    refute_empty result.errors
  end

  def test_empty_log
    assert_equal ['Không có lần dựng nào trong nhật ký'], Verifier.verify([], SPEC).errors
  end
end
