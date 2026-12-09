# frozen_string_literal: true

# Đối chiếu một file nhật ký dựng (tmp/bridge-logs/*.json) với kích thước kỳ vọng.
#
#   make verify-log [FILE=...]    (hoặc: ruby bin/verify_build_log.rb <file.json>)
#
# Thoát 0: đạt; 1: có tấm lệch/thiếu; 2: không đọc được file hoặc sai định dạng.

require 'json'

root = File.expand_path('..', __dir__)
require File.join(root, 'extension/test/support/fake_sketchup')
require File.join(root, 'extension/test/support/build_verifier')

def fail_input(message)
  warn message
  exit 2
end

path = ARGV[0]
fail_input('Cách dùng: ruby bin/verify_build_log.rb <file.json>') if path.nil? || path.empty?
fail_input("Không thấy file: #{path}") unless File.file?(path)

begin
  log = JSON.parse(File.read(path))
rescue JSON::ParserError => e
  fail_input("File không phải JSON hợp lệ: #{path} (#{e.message[0, 80]})")
end

unless log.is_a?(Hash) && log['version'] == 1
  fail_input("File nhật ký không đúng định dạng (cần version = 1): #{path}")
end
spec = log.dig('params', 'spec')
calls = log['calls']
fail_input("File nhật ký thiếu spec hoặc calls: #{path}") unless spec.is_a?(Hash) && calls.is_a?(Array)

result = AICabinet::Testing::BuildVerifier.verify(calls, spec)
if result.ok
  puts "ĐẠT: #{result.panels.size} tấm khớp (sai lệch ≤ 0,5 mm), 1 bước Undo"
  exit 0
end

puts 'KHÔNG ĐẠT:'
result.errors.each { |error| puts "  - #{error}" }
exit 1
