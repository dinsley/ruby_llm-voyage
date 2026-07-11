# frozen_string_literal: true

require 'test_helper'

class RerankingTest < Minitest::Test
  ENDPOINT = 'https://api.voyageai.com/v1/rerank'

  def test_reranks_documents_and_returns_typed_results
    request = stub_request(:post, ENDPOINT)
              .with(
                body: {
                  query: 'saml setup',
                  documents: ['password help', 'configure saml'],
                  model: 'rerank-2.5-lite',
                  top_k: 1,
                  return_documents: true,
                  truncation: false
                }.to_json
              )
              .to_return(
                status: 200,
                headers: { 'Content-Type' => 'application/json' },
                body: {
                  data: [{ index: 1, relevance_score: 0.98, document: 'configure saml' }],
                  model: 'rerank-2.5-lite',
                  usage: { total_tokens: 7 }
                }.to_json
              )
    provider = RubyLLM::Providers::Voyage.new(build_config)

    result = provider.rerank(
      query: 'saml setup', documents: ['password help', 'configure saml'], model: 'rerank-2.5-lite',
      top_k: 1, return_documents: true, truncation: false
    )

    assert_requested request
    assert_instance_of RubyLLM::Voyage::Reranking, result
    assert_equal 1, result.results.first.index
    assert_in_delta 0.98, result.results.first.relevance_score
    assert_equal 'configure saml', result.results.first.document
    assert_equal 7, result.input_tokens
  end

  def test_reorder_maps_results_back_to_the_original_collection
    stub_request(:post, ENDPOINT).to_return(
      status: 200,
      headers: { 'Content-Type' => 'application/json' },
      body: {
        data: [{ index: 2, relevance_score: 0.9 }, { index: 0, relevance_score: 0.4 }],
        model: 'rerank-2.5-lite'
      }.to_json
    )
    candidates = %i[password saml billing]

    result = RubyLLM::Providers::Voyage.new(build_config).rerank(
      query: 'saml setup', documents: %w[password saml billing], model: 'rerank-2.5-lite', top_k: 2
    )

    assert_equal %i[billing password], result.reorder(candidates)
  end

  def test_reorder_raises_when_the_collection_is_too_small
    reranking = RubyLLM::Voyage::Reranking.new(
      results: [RubyLLM::Voyage::RerankResult.new(index: 5, relevance_score: 0.9)]
    )

    assert_raises(IndexError) { reranking.reorder(%w[only-one]) }
  end

  def test_omits_unset_rerank_options
    request = stub_request(:post, ENDPOINT)
              .with(body: { query: 'ruby', documents: ['rails'], model: 'rerank-2.5-lite' }.to_json)
              .to_return(
                status: 200,
                headers: { 'Content-Type' => 'application/json' },
                body: { data: [{ index: 0, relevance_score: 0.5 }] }.to_json
              )

    RubyLLM::Providers::Voyage.new(build_config).rerank(
      query: 'ruby', documents: ['rails'], model: 'rerank-2.5-lite'
    )

    assert_requested request
  end
end
