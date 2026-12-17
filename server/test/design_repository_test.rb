# frozen_string_literal: true

require_relative 'db_test_helper'

class DesignRepositoryTest < Minitest::Test
  include DBTestHelpers

  def create(name = 'Tủ A', type = 'wardrobe', is_template: false)
    repo.create(name: name, spec: valid_spec(type), is_template: is_template, revision: { source: 'manual' })
  end

  def test_create_then_find_has_one_manual_revision
    design = create
    found = repo.find(design[:id])
    assert_equal 'Tủ A', found[:name]
    assert_equal 'wardrobe', found[:furniture_type]
    assert_equal 'wardrobe', found[:spec]['type']
    assert_equal 1, found[:revisions].size
    assert_equal 'manual', found[:revisions].first[:source]
  end

  def test_create_defaults_to_active_workshop
    workshop = AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection).active
    assert_equal workshop[:id], create[:workshop_id]
  end

  def test_every_path_carries_workshop_name
    other = AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection).active
    design = create
    expected = { id: other[:id], name: other[:name] }
    assert_equal expected, design[:workshop]
    assert_equal expected, repo.find(design[:id])[:workshop]
    assert_equal expected, repo.list.first[:workshop]
    assert_equal expected, repo.update(design[:id], name: 'Mới')[:workshop]
  end

  def test_list_filters_by_workshop_id
    workshops = AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection)
    default = workshops.active![:id]
    base = workshops.active!
    other = workshops.create(JSON.parse(JSON.generate(base)).slice(*AIFurniture::Repositories::WorkshopRepository::FIELDS, 'materials')
                                 .merge('name' => 'Xưởng B'))
    a = create('A')
    b = repo.create(name: 'B', spec: valid_spec, revision: { source: 'manual' }, workshop_id: other[:id])
    assert_equal [b[:id]], repo.list(workshop_id: other[:id]).map { |d| d[:id] }
    assert_equal [a[:id]], repo.list(workshop_id: default).map { |d| d[:id] }
    assert_equal 2, repo.list.size
  end

  def test_update_with_same_spec_adds_no_revision
    design = create
    repo.update(design[:id], name: 'Tên mới', spec: valid_spec, revision: { source: 'manual' })
    found = repo.find(design[:id])
    assert_equal 'Tên mới', found[:name]
    assert_equal 1, found[:revisions].size
  end

  def test_update_with_new_spec_adds_revision_newest_first
    design = create
    spec = valid_spec
    spec['cabinet']['width'] = 1500
    repo.update(design[:id], spec: spec,
                             revision: { source: 'ai', prompt: 'rộng 1m5', model: 'claude-opus-5-5',
                                         input_tokens: 10, output_tokens: 5 })
    found = repo.find(design[:id])
    assert_equal 2, found[:revisions].size
    newest = found[:revisions].first
    assert_equal 'ai', newest[:source]
    assert_equal 'rộng 1m5', newest[:prompt]
    assert_equal 1500, newest[:spec]['cabinet']['width']
    assert_equal 1500, found[:spec]['cabinet']['width']
  end

  def test_update_type_follows_spec
    design = create
    repo.update(design[:id], spec: valid_spec('bed'), revision: { source: 'manual' })
    assert_equal 'bed', repo.find(design[:id])[:furniture_type]
  end

  def test_list_filters_templates_and_omits_revisions
    create('Thường')
    create('Mẫu', 'bed', is_template: true)
    names = repo.list(template: true).map { |d| d[:name] }
    assert_equal ['Mẫu'], names
    assert_equal 2, repo.list.size
    refute repo.list.first.key?(:revisions)
  end

  def test_list_newest_updated_first
    a = create('A')
    create('B')
    repo.update(a[:id], name: 'A2')
    assert_equal 'A2', repo.list.first[:name]
  end

  def test_delete_removes_design_and_revisions
    design = create
    assert repo.delete(design[:id])
    assert_nil repo.find(design[:id])
    assert_equal 0, AIFurniture::DB.connection[:design_revisions].where(design_id: design[:id]).count
    refute repo.delete(design[:id])
  end

  def test_update_missing_returns_nil
    assert_nil repo.update(999_999, name: 'x')
  end

  def test_list_filters_by_type
    create('Tủ áo mẫu', 'wardrobe', is_template: true)
    create('Giường mẫu', 'bed', is_template: true)
    assert_equal ['Tủ áo mẫu'], repo.list(template: true, type: 'wardrobe').map { |d| d[:name] }
    assert_empty repo.list(type: 'khong_co')
  end

  def test_list_filters_by_name_case_insensitive
    create('Tủ áo 3 cánh')
    create('Giường 1m6', 'bed')
    assert_equal ['Tủ áo 3 cánh'], repo.list(q: 'tủ ÁO').map { |d| d[:name] }
  end

  def test_list_name_filter_treats_percent_and_underscore_literally
    create('Giảm 50%')
    create('Tủ 500')
    create('Tủ_A')
    create('TủBA')
    assert_equal ['Giảm 50%'], repo.list(q: '50%').map { |d| d[:name] }
    assert_equal ['Tủ_A'], repo.list(q: 'ủ_').map { |d| d[:name] }
  end
end
