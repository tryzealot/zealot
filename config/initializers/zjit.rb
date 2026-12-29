# frozen_string_literal: true

# Disable ZJIT with ZEALOT_DISABLE_ZJIT=true, enabled by default when supported.
RubyVM::ZJIT.enable if defined?(RubyVM::ZJIT) && ENV['ZEALOT_DISABLE_ZJIT'] != 'true'
