# frozen_string_literal: true

module RubyLLM
  module Providers
    class Voyage
      # Voyage contextualized chunk embedding mapping.
      # @api private
      module ContextualizedEmbeddings
        # Executes a contextualized chunk embedding request.
        # @return [RubyLLM::Voyage::ContextualizedEmbedding]
        def contextualized_embed(inputs, model:, input_type: RubyLLM::Voyage::UNSET, dimensions: nil,
                                 output_dtype: RubyLLM::Voyage::UNSET,
                                 encoding_format: RubyLLM::Voyage::UNSET, auto_chunk: nil, chunk_size: nil,
                                 chunk_overlap: nil, provider_options: {})
          payload = {
            inputs: inputs,
            model: model,
            input_type: contextualized_option(input_type, :voyage_default_input_type),
            output_dimension: dimensions || @config.voyage_default_output_dimension,
            output_dtype: contextualized_option(output_dtype, :voyage_default_output_dtype),
            encoding_format: contextualized_option(encoding_format, :voyage_default_encoding_format),
            enable_auto_chunking: auto_chunk,
            chunk_size: chunk_size,
            chunk_overlap: chunk_overlap
          }.compact.merge(provider_options.transform_keys(&:to_sym))
          response = @connection.post('contextualizedembeddings', payload)
          parse_contextualized_response(response, output_dtype: payload[:output_dtype])
        end

        private

        def contextualized_option(value, config_key)
          value = @config.public_send(config_key) if value.equal?(RubyLLM::Voyage::UNSET)
          value&.to_s
        end

        def parse_contextualized_response(response, output_dtype: nil)
          body = response.body
          results = body.fetch('data').map do |group|
            chunks = group.fetch('data').map do |item|
              vector = item.fetch('embedding')
              vector = RubyLLM::Voyage::VectorDecoder.decode(vector, output_dtype) if vector.is_a?(String)
              RubyLLM::Voyage::ContextualizedChunk.new(
                embedding: vector,
                index: item.fetch('index'),
                text: item['text']
              )
            end
            RubyLLM::Voyage::ContextualizedResult.new(chunks: chunks, index: group.fetch('index'))
          end

          RubyLLM::Voyage::ContextualizedEmbedding.new(
            results: results,
            model: body['model'],
            input_tokens: body.dig('usage', 'total_tokens') || 0,
            chunker_version: body['chunker_version']
          )
        end
      end
    end
  end
end
