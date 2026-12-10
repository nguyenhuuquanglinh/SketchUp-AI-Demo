# frozen_string_literal: true

require_relative 'test_helper'
require_relative '../lib/ai_furniture/services/workshop_profile'

class WorkshopProfileTest < Minitest::Test
  Profile = AIFurniture::Services::WorkshopProfile

  def default_workshop
    {
      id: 1, name: 'Xưởng mặc định', back_thickness: 6, door_gap: 3, drawer_slide_gap: 13,
      drawer_slide_length: 350, edge_banding: 'exposed',
      materials: [
        { name: 'MDF thường', color: '#F2F0EB', thickness: 17, sheet_length: 2440, sheet_width: 1220,
          is_default: true, note: '' },
        { name: 'MDF lõi xanh', color: '#DDE5D8', thickness: 17, sheet_length: 2440, sheet_width: 1220,
          is_default: false, note: 'chống ẩm' }
      ]
    }
  end

  def workshop_a
    default_workshop.merge(
      id: 2, name: 'Xưởng A', door_gap: 4,
      materials: [{ name: 'MDF lõi xanh', color: '#DDE5D8', thickness: 17, sheet_length: 2440, sheet_width: 1220,
                    is_default: true, note: '' }]
    )
  end

  def catalog_spec
    AICabinet::Core::Catalog.entries.find { |e| e['type'] == 'wardrobe' }['default_spec']
  end

  def test_unknown_material_falls_back_to_default_with_note
    spec = Profile.apply(catalog_spec, workshop_a)
    assert_equal 4, spec['production']['door_gap']
    assert_equal 'MDF lõi xanh', spec['material']['name']
    assert_equal '#DDE5D8', spec['material']['color']
    assert_includes spec['notes'], 'Xưởng không có MDF thường, dùng MDF lõi xanh'
  end

  def test_note_is_not_duplicated
    once = Profile.apply(catalog_spec, workshop_a)
    twice = Profile.apply(once.merge('material' => catalog_spec['material']), workshop_a)
    assert_equal 1, twice['notes'].count('Xưởng không có MDF thường, dùng MDF lõi xanh')
  end

  def test_known_material_matches_ignoring_case_and_spaces
    spec = catalog_spec.merge('material' => catalog_spec['material'].merge('name' => ' mdf THƯỜNG '))
    applied = Profile.apply(spec, default_workshop)
    assert_equal 'MDF thường', applied['material']['name']
    assert_equal 17, applied['material']['door_thickness']
    assert_equal 6, applied['material']['back_thickness']
    assert_equal 2440, applied['material']['sheet_length']
    assert_empty applied['notes']
  end

  def test_does_not_mutate_input
    spec = catalog_spec
    before = Marshal.load(Marshal.dump(spec))
    Profile.apply(spec, workshop_a)
    assert_equal before, spec
  end

  def test_keep_snapshot_restores_saved_material_and_production
    saved = AICabinet::Core::FurnitureFactory.build(catalog_spec).spec
    sent = Marshal.load(Marshal.dump(saved))
    sent['material']['thickness'] = 17
    sent['production']['door_gap'] = 4
    sent['cabinet']['width'] = 1500
    kept = Profile.keep_snapshot(sent, saved)
    assert_equal saved['material'], kept['material']
    assert_equal saved['production'], kept['production']
    assert_equal 1500, kept['cabinet']['width']
    assert_equal 4, sent['production']['door_gap']
  end
end
