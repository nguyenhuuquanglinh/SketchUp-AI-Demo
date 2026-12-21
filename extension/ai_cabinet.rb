# frozen_string_literal: true

# File loader: SketchUp đọc file này từ thư mục Plugins và đăng ký extension.
# Code thật nằm trong thư mục ai_cabinet/, chỉ được nạp khi extension bật.

require 'sketchup.rb'
require 'extensions.rb'
# Version chỉ khai báo một chỗ (ai_cabinet/version.rb); file đó không có logic nên nạp sớm vẫn an toàn.
require_relative 'ai_cabinet/version'

module AICabinet
  PLUGIN_ID = 'ai_cabinet'

  unless file_loaded?(__FILE__)
    ex = SketchupExtension.new('AI Furniture', File.join(PLUGIN_ID, 'main'))
    ex.description = 'Tạo tủ, giường, kệ… trong SketchUp từ mô tả bằng lời, dùng AI (Claude).'
    ex.version = AICabinet::VERSION
    ex.creator = 'nguyenhuuquanglinh'
    ex.copyright = '2026'
    Sketchup.register_extension(ex, true)
    file_loaded(__FILE__)
  end
end
