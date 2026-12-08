# frozen_string_literal: true

require_relative 'test_helper'
require_relative '../lib/ai_furniture/db'

# Mỗi test chạy trong một transaction rồi rollback (database ai_furniture_test).
module DBTestHelpers
  def run(*args, &block)
    result = nil
    AIFurniture::DB.connection.transaction(rollback: :always, auto_savepoint: true) { result = super }
    result
  end

  def repo
    @repo ||= AIFurniture::Repositories::DesignRepository.new(AIFurniture::DB.connection)
  end

  def valid_spec(type = 'wardrobe')
    AICabinet::Core::FurnitureFactory.build('type' => type).spec
  end
end
