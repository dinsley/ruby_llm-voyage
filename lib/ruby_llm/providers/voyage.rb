# frozen_string_literal: true

module RubyLLM
  # Provider implementations registered with RubyLLM.
  module Providers
    # Voyage retrieval API provider for RubyLLM.
    #
    # Most applications should use +RubyLLM.embed+ or
    # {RubyLLM::Voyage.embed} instead of instantiating this class directly.
    class Voyage < Provider
      require 'ruby_llm/providers/voyage/embeddings'
      require 'ruby_llm/providers/voyage/reranking'
      require 'ruby_llm/providers/voyage/contextualized_embeddings'
      require 'ruby_llm/providers/voyage/files'

      include Voyage::Embeddings
      include Voyage::Reranking
      include Voyage::ContextualizedEmbeddings
      include Voyage::Files

      # Returns the configured Voyage API base URL.
      # @return [String]
      def api_base
        @config.voyage_api_base || 'https://api.voyageai.com/v1'
      end

      # Returns authentication headers for Voyage requests.
      # @return [Hash{String => String}]
      def headers
        { 'Authorization' => "Bearer #{@config.voyage_api_key}" }
      end

      # RubyLLM 1.x does not expose per-request provider options for embeddings,
      # so the extension's facade calls this richer provider method directly.
      #
      # @api private
      # @param text [String, Array<String>]
      # @param model [String]
      # @param dimensions [Integer, nil]
      # @param provider_options [Hash]
      # @return [RubyLLM::Embedding]
      def embed(text, model:, dimensions: nil, provider_options: {}, **options)
        payload = render_embedding_payload(text, model:, dimensions:, **options)
                  .merge(provider_options.transform_keys(&:to_sym))
        response = @connection.post(embedding_url(model:), payload)
        parse_embedding_response(response, model:, text:, output_dtype: payload[:output_dtype])
      end

      class << self
        # Lists configuration keys registered for the Voyage provider.
        # @return [Array<Symbol>]
        # @api private
        def configuration_options
          %i[
            voyage_api_key
            voyage_api_base
            voyage_default_input_type
            voyage_default_truncation
            voyage_default_output_dimension
            voyage_default_output_dtype
            voyage_default_encoding_format
          ]
        end

        # Lists configuration keys required to use the Voyage provider.
        # @return [Array<Symbol>]
        # @api private
        def configuration_requirements
          %i[voyage_api_key]
        end

        # Indicates that Voyage model IDs can be used without registry entries.
        # @return [Boolean]
        def assume_models_exist?
          true
        end
      end
    end
  end
end
