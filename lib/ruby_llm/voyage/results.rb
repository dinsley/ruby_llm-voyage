# frozen_string_literal: true

module RubyLLM
  module Voyage
    # One document returned by a reranking request.
    RerankResult = Struct.new(:index, :relevance_score, :document, keyword_init: true)

    # Typed result returned by {Voyage.rerank}.
    Reranking = Struct.new(:results, :model, :input_tokens, keyword_init: true) do
      # Reorders the original candidate collection by relevance.
      #
      # Pass the same collection whose contents were sent as +documents:+.
      # Returns the matching items in reranked order, truncated to +top_k+
      # when one was requested.
      #
      # @param collection [Array, #to_a] candidates in their original order
      # @return [Array] the reranked items
      # @raise [IndexError] when the collection is smaller than the
      #   document list that was reranked
      #
      # @example
      #   reranking = RubyLLM::Voyage.rerank(
      #     query: query, documents: articles.map(&:content), top_k: 5
      #   )
      #   reranking.reorder(articles) # => the five most relevant articles
      def reorder(collection)
        items = collection.to_a
        results.map { |result| items.fetch(result.index) }
      end
    end

    # One contextualized chunk and its vector.
    ContextualizedChunk = Struct.new(:embedding, :index, :text, keyword_init: true) do
      # Summarizes the vector so console output stays readable.
      # @return [String]
      def inspect
        dimensions = embedding.respond_to?(:length) ? "[#{embedding.length} values]" : embedding.inspect
        "#<RubyLLM::Voyage::ContextualizedChunk index=#{index} embedding=#{dimensions} " \
          "text=#{text&.slice(0, 60).inspect}>"
      end
    end

    # Contextualized chunks belonging to one input document or query.
    ContextualizedResult = Struct.new(:chunks, :index, keyword_init: true)

    # Typed result returned by {Voyage.contextualized_embed}.
    ContextualizedEmbedding = Struct.new(
      :results,
      :model,
      :input_tokens,
      :chunker_version,
      keyword_init: true
    )

    # Metadata for a file managed by Voyage's Files API.
    VoyageFile = Struct.new(
      :id,
      :object,
      :purpose,
      :filename,
      :bytes,
      :created_at,
      :expires_at,
      :raw,
      keyword_init: true
    )

    # A cursor-based page returned by a Voyage list endpoint.
    Page = Struct.new(:data, :first_id, :last_id, :has_more, :raw, keyword_init: true)

    # Result of an all-or-nothing bulk file deletion.
    FileDeletion = Struct.new(:file_ids, :deleted, :raw, keyword_init: true)
  end
end
