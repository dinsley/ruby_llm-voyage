# frozen_string_literal: true

module RubyLLM
  module Providers
    class Voyage
      # Voyage reranking request and response mapping.
      # @api private
      module Reranking
        # Executes a Voyage reranking request.
        # @return [RubyLLM::Voyage::Reranking]
        def rerank(query:, documents:, model:, top_k: nil, return_documents: RubyLLM::Voyage::UNSET,
                   truncation: RubyLLM::Voyage::UNSET, provider_options: {})
          payload = {
            query: query,
            documents: documents,
            model: model,
            top_k: top_k,
            return_documents: return_documents,
            truncation: truncation
          }.reject { |_key, value| value.nil? || value.equal?(RubyLLM::Voyage::UNSET) }
           .merge(provider_options.transform_keys(&:to_sym))
          response = @connection.post('rerank', payload)
          parse_rerank_response(response)
        end

        private

        def parse_rerank_response(response)
          body = response.body
          results = body.fetch('data').map do |item|
            RubyLLM::Voyage::RerankResult.new(
              index: item.fetch('index'),
              relevance_score: item.fetch('relevance_score'),
              document: item['document']
            )
          end

          RubyLLM::Voyage::Reranking.new(
            results: results,
            model: body['model'],
            input_tokens: body.dig('usage', 'total_tokens') || 0
          )
        end
      end
    end
  end
end
