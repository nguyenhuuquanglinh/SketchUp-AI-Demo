# frozen_string_literal: true

require 'minitest/autorun'
require_relative 'support/fake_sketchup'
require_relative '../ai_cabinet/settings'

class SettingsTest < Minitest::Test
  Settings = AICabinet::Settings

  def setup
    Sketchup.defaults_store.clear
  end

  def test_defaults
    assert_equal 9876, Settings.port
    assert_equal '', Settings.token
    assert_equal 'http://localhost:5173', Settings.web_url
  end

  def test_update_persists_and_strips
    errors = Settings.update(port: '9999', token: '  abc  ', web_url: 'http://localhost:3000 ')
    assert_empty errors
    assert_equal 9999, Settings.port
    assert_equal 'abc', Settings.token
    assert_equal 'http://localhost:3000', Settings.web_url
  end

  def test_update_rejects_bad_port_and_keeps_old_values
    Settings.update(port: 9000, token: 'old', web_url: 'http://localhost:5173')
    errors = Settings.update(port: '70000', token: 'new', web_url: 'http://localhost:5173')
    refute_empty errors
    assert_equal 9000, Settings.port
    assert_equal 'old', Settings.token
  end

  def test_update_rejects_non_http_url
    refute_empty Settings.update(port: 9876, token: 't', web_url: 'file:///etc/passwd')
  end
end
