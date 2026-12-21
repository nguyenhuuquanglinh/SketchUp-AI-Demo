# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require 'fileutils'
require 'pathname'
require_relative 'support/zip_reader'
require_relative '../../bin/package_files'

# Gói .rbz cài qua Extension Manager: đủ file lúc nạp, không lọt file dev / bí mật,
# mọi require trỏ vào file có trong gói, và đúng version phát hành.
class PackageTest < Minitest::Test
  EXTENSION_DIR = File.expand_path('..', __dir__)
  RELEASE_VERSION = '1.0.0'
  # Thư viện có sẵn trong Ruby của SketchUp — không cần nằm trong gói.
  STDLIB = %w[sketchup.rb extensions.rb json fileutils socket zlib].freeze
  # Dấu vết đường dẫn chỉ có ở máy dev / container — không được xuất hiện trong gói.
  DEV_ONLY = [%r{extension/test}, %r{tmp/bridge-logs}, /\.dev_url/, %r{\A/app/|['"]/app/}, /fake_bridge/].freeze

  def list
    @list ||= PackageFiles.list(EXTENSION_DIR)
  end

  def test_contains_loader_and_every_ruby_file_of_the_extension
    assert_equal 'ai_cabinet.rb', list.first
    sources = Dir.glob(File.join(EXTENSION_DIR, 'ai_cabinet', '**', '*.rb'))
                 .map { |p| Pathname.new(p).relative_path_from(Pathname.new(EXTENSION_DIR)).to_s }
    assert_equal sources.sort, (list - ['ai_cabinet.rb']).sort
    %w[ai_cabinet/main.rb ai_cabinet/version.rb ai_cabinet/settings.rb ai_cabinet/bridge/server.rb
       ai_cabinet/bridge/controller.rb ai_cabinet/core/furniture_factory.rb
       ai_cabinet/sketchup/furniture_builder.rb ai_cabinet/ui/dialog.rb].each do |required|
      assert_includes list, required
    end
  end

  def test_excludes_tests_hidden_tmp_logs_and_secrets
    Dir.mktmpdir do |dir|
      FileUtils.cp_r(File.join(EXTENSION_DIR, 'ai_cabinet'), dir)
      FileUtils.cp(File.join(EXTENSION_DIR, 'ai_cabinet.rb'), dir)
      junk = %w[
        ai_cabinet/.DS_Store ai_cabinet/core/.DS_Store ai_cabinet/.dev_url ai_cabinet/.env
        ai_cabinet/tmp/bridge.json ai_cabinet/logs/x.json ai_cabinet/bridge.log
        ai_cabinet/test/foo_test.rb ai_cabinet/core/foo_test.rb
        ai_cabinet/bridge_token.txt ai_cabinet/token.json ai_cabinet/secrets.rb ai_cabinet/key.pem
        ai_cabinet/main.rb.bak ai_cabinet/notes.md
      ]
      junk.each do |rel|
        FileUtils.mkdir_p(File.dirname(File.join(dir, rel)))
        File.write(File.join(dir, rel), 'x')
      end
      FileUtils.mkdir_p(File.join(dir, 'test'))
      File.write(File.join(dir, 'test', 'outside_test.rb'), 'x')

      packaged = PackageFiles.list(dir)
      assert_equal list, packaged, "Lọt file thừa: #{(packaged - list).inspect}"
    end
  end

  def test_every_require_points_to_a_file_in_the_package
    missing = []
    list.select { |rel| rel.end_with?('.rb') }.each do |rel|
      File.read(File.join(EXTENSION_DIR, rel)).scan(/^\s*(require_relative|require|Sketchup\.require)\s*\(?\s*['"]([^'"]+)['"]/) do |kind, target|
        next if kind == 'require' && STDLIB.include?(target)

        base = kind == 'require_relative' ? File.dirname(rel) : '.'
        path = Pathname.new(File.join(base, target)).cleanpath.to_s
        path += '.rb' unless path.end_with?('.rb')
        missing << "#{rel}: #{kind} '#{target}'" unless list.include?(path)
      end
    end
    assert_empty missing
  end

  def test_loader_entry_point_is_in_the_package
    loader = File.read(File.join(EXTENSION_DIR, 'ai_cabinet.rb'))
    entry = loader[/SketchupExtension\.new\([^,]+,\s*File\.join\(PLUGIN_ID,\s*'([^']+)'\)/, 1]
    assert_equal 'main', entry
    assert_includes list, "ai_cabinet/#{entry}.rb"
  end

  def test_no_dev_only_paths_in_packaged_code
    offenders = list.flat_map do |rel|
      text = File.read(File.join(EXTENSION_DIR, rel))
      DEV_ONLY.select { |re| text =~ re }.map { |re| "#{rel} khớp #{re.inspect}" }
    end
    assert_empty offenders
  end

  def test_built_rbz_holds_exactly_the_list_and_release_version
    skip 'Không có lệnh zip trong môi trường này' unless system('command -v zip >/dev/null 2>&1')

    Dir.mktmpdir do |dir|
      out = File.join(dir, "ai_cabinet-#{RELEASE_VERSION}.rbz")
      assert PackageFiles.build(EXTENSION_DIR, out), 'zip lỗi'
      zip = ZipReader.new(out)
      assert_equal list.sort, zip.names.sort
      assert_equal RELEASE_VERSION, zip.read('ai_cabinet/version.rb')[/VERSION\s*=\s*'([^']+)'/, 1]
      loader = zip.read('ai_cabinet.rb')
      assert_match(/require_relative 'ai_cabinet\/version'/, loader)
      assert_match(/ex\.version\s*=\s*AICabinet::VERSION/, loader)
    end
  end
end
