# frozen_string_literal: true

# File loader: SketchUp đọc file này từ thư mục Plugins và đăng ký extension.
# Code thật nằm trong thư mục ai_cabinet/, chỉ được nạp khi extension bật.

require 'sketchup.rb'
require 'extensions.rb'

module AICabinet
  PLUGIN_ID = 'ai_cabinet'

  unless file_loaded?(__FILE__)
    ex = SketchupExtension.new('AI Furniture', File.join(PLUGIN_ID, 'main'))
    ex.description = 'Tạo tủ, giường, kệ… trong SketchUp từ mô tả bằng lời, dùng AI (Claude).'
    ex.version = '0.2.0'
    ex.creator = 'nguyenhuuquanglinh'
    ex.copyright = '2026'
    Sketchup.register_extension(ex, true)
    file_loaded(__FILE__)
  end
end
