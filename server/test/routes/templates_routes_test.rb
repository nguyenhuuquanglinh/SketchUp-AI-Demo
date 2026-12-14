# frozen_string_literal: true

require_relative '../db_test_helper'

# Lưu thiết kế thành mẫu, dùng mẫu tạo thiết kế mới, mẫu không bị sửa nội dung.
class TemplatesRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  READ_ONLY = 'Mẫu không sửa nội dung được. Dùng mẫu này để tạo thiết kế mới.'

  def workshops
    AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection)
  end

  def second_workshop
    base = workshops.active!
    workshops.create(JSON.parse(JSON.generate(base)).slice(*AIFurniture::Repositories::WorkshopRepository::FIELDS, 'materials')
                         .merge('name' => 'Xưởng B'))
  end

  def manual(name, spec, **opts)
    repo.create(name: name, spec: spec, revision: { source: 'manual' }, **opts)
  end

  def template(name = 'Tủ áo chuẩn', spec = valid_spec, **opts)
    manual(name, spec, is_template: true, **opts)
  end

  def three_section_wardrobe
    AICabinet::Core::FurnitureFactory.build(
      'type' => 'wardrobe',
      'cabinet' => { 'width' => 1800, 'sections' => [
        { 'width_ratio' => 1 }, { 'width_ratio' => 2 }, { 'width_ratio' => 1 }
      ] }
    ).spec
  end

  def test_save_as_template_copies_into_same_workshop
    other = second_workshop
    design = manual('Tủ khách A', valid_spec, workshop_id: other[:id])

    post_json "/api/v1/designs/#{design[:id]}/template", 'name' => 'Tủ áo chuẩn'
    assert_equal 201, last_response.status
    copy = json['design']
    refute_equal design[:id], copy['id']
    assert_equal true, copy['is_template']
    assert_equal 'Tủ áo chuẩn', copy['name']
    assert_equal other[:id], copy['workshop_id']
    assert_equal design[:spec].merge('name' => 'Tủ áo chuẩn'), copy['spec'] # tên trong spec theo tên mẫu
    assert_equal false, repo.find(design[:id])[:is_template]
  end

  def test_save_as_template_requires_name
    design = manual('Tủ', valid_spec)
    post_json "/api/v1/designs/#{design[:id]}/template", 'name' => '  '
    assert_equal 400, last_response.status
  end

  def test_use_template_creates_new_design_and_keeps_template
    tpl = template
    before = repo.find(tpl[:id])

    post_json "/api/v1/designs/#{tpl[:id]}/use", {}
    assert_equal 201, last_response.status
    made = json['design']
    refute_equal tpl[:id], made['id']
    assert_equal false, made['is_template']
    assert_equal 'Tủ áo chuẩn', made['name']
    assert_equal 'Tủ áo chuẩn', made['spec']['name'] # nút Lưu gửi spec.name: phải trùng tên thiết kế
    assert_equal tpl[:workshop_id], made['workshop_id']

    after = repo.find(tpl[:id])
    assert_equal before[:spec], after[:spec]
    assert_equal before[:updated_at], after[:updated_at]
    assert_equal 1, after[:revisions].size
  end

  def test_use_template_width_override_keeps_section_ratios
    tpl = template('Tủ 3 khoang', three_section_wardrobe)

    post_json "/api/v1/designs/#{tpl[:id]}/use", 'spec_overrides' => { 'cabinet' => { 'width' => 2400 } }
    assert_equal 201, last_response.status
    spec = json['design']['spec']
    assert_equal 2400, spec['cabinet']['width']
    assert_equal [1, 2, 1], spec['cabinet']['sections'].map { |s| s['width_ratio'] }

    # Ván 17: lòng 2400 − 2 hông − 2 vách = 2400 − 4 × 17 = 2332 → khoang 583 / 1166 / 583.
    panels = AICabinet::Core::FurnitureFactory.build(spec).panels
    t = 17
    dividers = panels.select { |p| p.role == :divider }.map(&:x).sort
    widths = [dividers[0] - t, dividers[1] - (dividers[0] + t), (2400 - t) - (dividers[1] + t)]
    [583, 1166, 583].zip(widths).each { |want, got| assert_in_delta want, got, 0.5 }
    assert_equal 1800, repo.find(tpl[:id])[:spec]['cabinet']['width']
  end

  def test_use_template_keeps_template_material_from_other_workshop
    other = second_workshop
    spec = valid_spec
    spec['material'] = spec['material'].merge('name' => 'MDF xưởng B')
    tpl = template('Mẫu xưởng B', spec, workshop_id: other[:id])
    refute_equal other[:id], workshops.active![:id]

    post_json "/api/v1/designs/#{tpl[:id]}/use", {}
    assert_equal 201, last_response.status
    assert_equal other[:id], json['design']['workshop_id']
    assert_equal 'MDF xưởng B', json['design']['spec']['material']['name']
  end

  def test_use_requires_template
    design = manual('Tủ', valid_spec)
    post_json "/api/v1/designs/#{design[:id]}/use", {}
    assert_equal 409, last_response.status
  end

  def test_use_rejects_bad_overrides
    tpl = template
    count = repo.list.size

    post_json "/api/v1/designs/#{tpl[:id]}/use", 'spec_overrides' => 'x'
    assert_equal 400, last_response.status
    post_json "/api/v1/designs/#{tpl[:id]}/use", 'spec_overrides' => { 'cabinet' => { 'width' => 50 } }
    assert_equal 422, last_response.status
    assert_equal count, repo.list.size
  end

  def test_patch_spec_on_template_is_rejected
    tpl = template
    spec = tpl[:spec].merge('name' => 'Đổi nội dung')

    patch_json "/api/v1/designs/#{tpl[:id]}", 'spec' => spec
    assert_equal 409, last_response.status
    assert_includes json['errors'], READ_ONLY
    assert_equal tpl[:spec], repo.find(tpl[:id])[:spec]
  end

  def test_rename_template
    tpl = template
    patch_json "/api/v1/designs/#{tpl[:id]}", 'name' => 'Tủ áo 3 cánh chuẩn'
    assert_equal 200, last_response.status
    assert_equal 'Tủ áo 3 cánh chuẩn', json['design']['name']
    assert_equal true, json['design']['is_template']
    # Ô "Tên" khi mở mẫu và tên thiết kế AI tạo từ mẫu đọc spec.name: phải theo tên mới.
    assert_equal 'Tủ áo 3 cánh chuẩn', json['design']['spec']['name']
    assert_equal tpl[:spec].merge('name' => 'Tủ áo 3 cánh chuẩn'), repo.find(tpl[:id])[:spec]
  end

  def test_delete_template_keeps_designs_made_from_it
    tpl = template
    post_json "/api/v1/designs/#{tpl[:id]}/use", {}
    made = json['design']

    delete "/api/v1/designs/#{tpl[:id]}"
    assert_equal 204, last_response.status
    get "/api/v1/designs/#{made['id']}"
    assert_equal 200, last_response.status
    assert_equal made['spec'], json['design']['spec']
    assert_equal 1, json['design']['revisions'].size
  end
end
