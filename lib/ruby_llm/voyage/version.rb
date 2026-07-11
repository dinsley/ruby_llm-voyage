# frozen_string_literal: true

module RubyLLM
  # Voyage retrieval integration for RubyLLM.
  #
  # Use {.embed_query} and {.embed_documents} for the two sides of retrieval,
  # {.embed} for request-level Voyage options, or the conventional
  # +RubyLLM.embed(..., provider: :voyage)+ interface.
  module Voyage
    # Current gem version.
    VERSION = '0.1.0'

    # Internal sentinel used to distinguish an omitted option from an explicit
    # +nil+ value.
    # @api private
    UNSET = Object.new.freeze
  end
end
