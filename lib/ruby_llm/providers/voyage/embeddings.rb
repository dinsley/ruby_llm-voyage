# frozen_string_literal: true

module RubyLLM
  module Providers
    class Voyage
      # Voyage embeddings request and response mapping.
      # @api private
      module Embeddings
        # Returns the embeddings endpoint relative to the configured API base.
        # @return [String]
        # @api private
        def embedding_url(...)
          'embeddings'
        end

        # Converts RubyLLM embedding arguments to a Voyage request body.
        # A +nil+ dimensions argument falls back to the configured
        # +voyage_default_output_dimension+.
        # @param text [String, Array<String>]
        # @param model [String]
        # @param dimensions [Integer, nil]
        # @param input_type [String, Symbol, nil]
        # @param truncation [Boolean, nil]
        # @param output_dtype [String, Symbol, nil]
        # @param encoding_format [String, Symbol, nil]
        # @return [Hash]
        # @api private
        def render_embedding_payload(text, model:, dimensions: nil, input_type: RubyLLM::Voyage::UNSET,
                                     truncation: RubyLLM::Voyage::UNSET, output_dtype: RubyLLM::Voyage::UNSET,
                                     encoding_format: RubyLLM::Voyage::UNSET)
          {
            model: model,
            input: text,
            input_type: enum_option(input_type, :voyage_default_input_type),
            truncation: configured_option(truncation, :voyage_default_truncation),
            output_dimension: dimensions || @config.voyage_default_output_dimension,
            output_dtype: enum_option(output_dtype, :voyage_default_output_dtype),
            encoding_format: enum_option(encoding_format, :voyage_default_encoding_format)
          }.compact
        end

        # Converts a Voyage response into a RubyLLM embedding result.
        # @param response [Faraday::Response]
        # @param model [String]
        # @param text [String, Array<String>]
        # @param output_dtype [String, Symbol, nil]
        # @return [RubyLLM::Embedding]
        # @raise [KeyError] when the response omits embedding data
        # @raise [ArgumentError] when Base64 data or its output type is invalid
        # @api private
        def parse_embedding_response(response, model:, text:, output_dtype: nil)
          data = response.body
          vectors = data.fetch('data').map { |item| item.fetch('embedding') }
          if vectors.first.is_a?(String)
            vectors.map! do |vector|
              RubyLLM::Voyage::VectorDecoder.decode(vector, output_dtype)
            end
          end
          vectors = vectors.first if vectors.length == 1 && !text.is_a?(Array)

          Embedding.new(
            vectors: vectors,
            model: data['model'] || model,
            input_tokens: data.dig('usage', 'total_tokens') || 0
          )
        end

        private

        def configured_option(value, config_key)
          value.equal?(RubyLLM::Voyage::UNSET) ? @config.public_send(config_key) : value
        end

        def enum_option(value, config_key)
          configured_option(value, config_key)&.to_s
        end
      end
    end
  end
end
