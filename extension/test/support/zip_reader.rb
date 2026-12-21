# frozen_string_literal: true

require 'zlib'

# Đọc file .zip/.rbz tối giản (chỉ đủ cho test đóng gói): liệt kê tên file và
# lấy nội dung một file (stored hoặc deflate). Không cần `unzip` trong container.
class ZipReader
  EOCD_SIG = [0x06054b50].pack('V')

  def initialize(path)
    @data = File.binread(path)
    @entries = read_central_directory
  end

  def names
    @entries.keys
  end

  def read(name)
    entry = @entries.fetch(name)
    offset = entry[:offset]
    name_len, extra_len = @data[offset + 26, 4].unpack('vv')
    start = offset + 30 + name_len + extra_len
    raw = @data[start, entry[:compressed_size]]
    case entry[:method]
    when 0 then raw
    when 8 then Zlib::Inflate.new(-Zlib::MAX_WBITS).inflate(raw)
    else raise ArgumentError, "Không hỗ trợ kiểu nén #{entry[:method]} (#{name})"
    end
  end

  private

  def read_central_directory
    eocd = @data.rindex(EOCD_SIG) or raise ArgumentError, 'Không phải file zip'
    count, _size, cd_offset = @data[eocd + 10, 10].unpack('vVV')
    entries = {}
    pos = cd_offset
    count.times do
      method = @data[pos + 10, 2].unpack1('v')
      compressed_size = @data[pos + 20, 4].unpack1('V')
      name_len, extra_len, comment_len = @data[pos + 28, 6].unpack('vvv')
      offset = @data[pos + 42, 4].unpack1('V')
      name = @data[pos + 46, name_len]
      entries[name] = { method: method, compressed_size: compressed_size, offset: offset }
      pos += 46 + name_len + extra_len + comment_len
    end
    entries
  end
end
