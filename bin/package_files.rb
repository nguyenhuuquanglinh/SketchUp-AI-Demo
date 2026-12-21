# frozen_string_literal: true

# Danh sách file đóng vào gói .rbz — nguồn duy nhất cho `make package` và test.
#
#   ruby bin/package_files.rb [thư-mục-extension]          # in mỗi dòng một đường dẫn tương đối
#   ruby bin/package_files.rb --zip OUT.rbz [thư-mục-ext]  # đóng gói đúng danh sách đó bằng `zip`
#
# Chạy được trên Ruby 2.6 (Ruby hệ thống macOS) và 3.2 (container).
# Chỉ lấy loader ai_cabinet.rb và file trong ai_cabinet/ có đuôi được phép;
# loại test, file ẩn (.DS_Store, .dev_url, .env…), tmp/log, và file có tên giống bí mật.
module PackageFiles
  LOADER = 'ai_cabinet.rb'
  ROOT_DIR = 'ai_cabinet'
  ALLOWED_EXTENSIONS = %w[.rb .html .css .js .json .png .jpg .svg].freeze
  EXCLUDED_DIRS = %w[test tests tmp log logs node_modules].freeze
  SECRET_NAME = /token|secret|credential|password|\.env\z|\.pem\z|\.key\z/i.freeze

  module_function

  # Trả về mảng đường dẫn tương đối (so với extension_dir), đã sắp xếp.
  def list(extension_dir)
    files = Dir.glob(File.join(extension_dir, ROOT_DIR, '**', '*'), File::FNM_DOTMATCH)
               .select { |path| File.file?(path) }
               .map { |path| path.sub(%r{\A#{Regexp.escape(extension_dir)}/?}, '') }
               .select { |rel| include?(rel) }
    ([LOADER] + files.sort).uniq
  end

  def include?(rel)
    parts = rel.split('/')
    return false if parts.any? { |p| p.start_with?('.') }
    return false if parts[0..-2].any? { |dir| EXCLUDED_DIRS.include?(dir) }

    name = parts.last
    return false if name =~ /_test\.rb\z/ || name =~ SECRET_NAME

    ALLOWED_EXTENSIONS.include?(File.extname(name).downcase)
  end

  # Tạo file .rbz (zip) chứa đúng list(extension_dir). Trả về true nếu zip chạy thành công.
  def build(extension_dir, output)
    output = File.expand_path(output)
    File.delete(output) if File.exist?(output)
    IO.popen(['zip', '-qX', output, '-@'], 'w', chdir: extension_dir) do |io|
      list(extension_dir).each { |rel| io.puts(rel) }
    end
    $?.success?
  end
end

if $PROGRAM_NAME == __FILE__
  args = ARGV.dup
  output = args.shift(2).last if args.first == '--zip'
  dir = File.expand_path(args[0] || File.join(__dir__, '..', 'extension'))
  if output
    exit(PackageFiles.build(dir, output) ? 0 : 1)
  else
    puts PackageFiles.list(dir)
  end
end
