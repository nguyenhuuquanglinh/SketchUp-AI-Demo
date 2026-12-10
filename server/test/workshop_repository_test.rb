# frozen_string_literal: true

require_relative 'db_test_helper'

class WorkshopRepositoryTest < Minitest::Test
  include DBTestHelpers

  def workshops
    @workshops ||= AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection)
  end

  def attrs(name)
    {
      'name' => name,
      'materials' => [{ 'name' => 'MDF', 'color' => '#FFFFFF', 'thickness' => 18, 'sheet_length' => 2440,
                        'sheet_width' => 1220, 'is_default' => true, 'note' => '' }],
      'back_thickness' => 6, 'door_gap' => 3, 'drawer_slide_gap' => 13,
      'drawer_slide_length' => 350, 'edge_banding' => 'exposed'
    }
  end

  def make(name)
    workshops.create(attrs(name))
  end

  def design_in(workshop_id)
    repo.create(name: 'Tủ', spec: valid_spec, revision: { source: 'manual' }, workshop_id: workshop_id)
  end

  def test_create_then_find
    created = make('Xưởng B')
    found = workshops.find(created[:id])
    assert_equal 'Xưởng B', found[:name]
    assert_equal false, found[:is_active]
    assert_equal 'MDF', found[:materials].first[:name]
    assert_equal 18, found[:materials].first[:thickness]
  end

  def test_find_missing_is_nil
    assert_nil workshops.find(-1)
  end

  def test_update_changes_fields
    id = make('Xưởng B')[:id]
    updated = workshops.update(id, attrs('Xưởng B2').merge('door_gap' => 4))
    assert_equal 'Xưởng B2', updated[:name]
    assert_equal 4, updated[:door_gap]
    assert_nil workshops.update(-1, attrs('x'))
  end

  def test_activate_leaves_exactly_one_active
    b = make('Xưởng B')[:id]
    workshops.activate(b)
    assert_equal b, workshops.active[:id]
    assert_equal 1, AIFurniture::DB.connection[:workshops].where(is_active: true).count
  end

  def test_delete_moves_designs_then_removes
    a = make('Xưởng A')[:id]
    b = make('Xưởng B')[:id]
    design = design_in(a)
    assert workshops.delete(a, move_to: b)
    assert_nil workshops.find(a)
    assert_equal b, repo.find(design[:id])[:workshop_id]
  end

  def test_list_has_design_count_sorted_by_name
    a = make('A Xưởng')[:id]
    2.times { design_in(a) }
    list = workshops.list
    assert_equal list.map { |w| w[:name] }, list.map { |w| w[:name] }.sort
    assert_equal 2, list.find { |w| w[:id] == a }[:design_count]
    assert_equal 2, workshops.design_count(a)
  end

  def test_names_except
    a = make('Xưởng A')[:id]
    names = workshops.names_except(a)
    assert_includes names, 'Xưởng mặc định'
    refute_includes names, 'Xưởng A'
  end

  def test_active_raises_clear_error_when_none_active
    AIFurniture::DB.connection[:workshops].update(is_active: false)
    error = assert_raises(AIFurniture::Repositories::WorkshopRepository::NoActiveWorkshop) do
      workshops.active!
    end
    assert_match(/xưởng/i, error.message)
  end
end
