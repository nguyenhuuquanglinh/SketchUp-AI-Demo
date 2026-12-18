# frozen_string_literal: true

# Cầu nối giả lập: chạy trên MÁY THẬT (Ruby hệ thống, kể cả 2.6) thay cho SketchUp,
# để thử luồng Docker → host.docker.internal → cầu nối mà chưa cần cài SketchUp.
#
#   make bridge-fake        (hoặc: ruby bin/fake_bridge.rb)
#
# Dùng đúng CommandRouter + Server của extension, với SketchUp API giả lập.

root = File.expand_path('..', __dir__)
require File.join(root, 'extension/test/support/fake_sketchup')
require File.join(root, 'extension/test/support/build_log_writer')
require File.join(root, 'extension/ai_cabinet/bridge/command_router')
require File.join(root, 'extension/ai_cabinet/bridge/server')

env_path = File.join(root, '.env')
abort 'Chưa có .env — chạy `make setup` trước.' unless File.exist?(env_path)

env = File.readlines(env_path).each_with_object({}) do |line, h|
  key, value = line.strip.split('=', 2)
  h[key] = value.to_s if key && !key.start_with?('#')
end
token = env['SKETCHUP_BRIDGE_TOKEN'].to_s
abort 'SKETCHUP_BRIDGE_TOKEN trong .env đang trống.' if token.empty?
port = (env['SKETCHUP_PORT'] || 9876).to_i

# Giả lập không ghi vào ~/Documents: file xuất (giữ chỗ, không phải .skp/.dae/.png thật) nằm trong tmp/.
export_dir = File.join(root, 'tmp', 'bridge-exports')
AICabinet::Bridge::Commands::ExportModel.export_dir = export_dir

model = Sketchup::Model.new
router = AICabinet::Bridge::CommandRouter.new(token: token, model_provider: -> { model })
writer = AICabinet::Testing::BuildLogWriter.new(File.join(root, 'tmp', 'bridge-logs'))
router = AICabinet::Testing::LoggingRouter.new(
  router, model: model, writer: writer,
          on_write: ->(paths) { puts "Nhật ký: #{paths.last}" }
)
server = AICabinet::Bridge::Server.new(router: router, port: port)
server.start
puts "Cầu nối giả lập đang nghe 127.0.0.1:#{port} (Ctrl+C để dừng)"
puts "File xuất (giả lập): #{export_dir} · ảnh chụp tạm (xoá ngay): #{AICabinet::Bridge::Commands::CaptureView.export_dir}"

trap('INT') { server.stop; exit }
trap('TERM') { server.stop; exit }
loop do
  server.poll
  sleep 0.05
end
