# frozen_string_literal: true

require 'minitest/autorun'

# RubyLLM 1.16 defines a generated configuration setter and then replaces it
# with a custom implementation. Ruby 4 warns about that intentional upstream
# redefinition while the gem is loaded, so silence warnings only for this
# require and immediately restore the caller's warning level.
original_verbose = $VERBOSE
begin
  $VERBOSE = nil
  require 'ruby_llm-voyage'
ensure
  $VERBOSE = original_verbose
end

require 'webmock/minitest'

module Minitest
  class Test
    def build_config(**overrides)
      RubyLLM::Configuration.new.tap do |config|
        config.voyage_api_key = 'test-key'
        overrides.each { |key, value| config.public_send("#{key}=", value) }
      end
    end
  end
end
