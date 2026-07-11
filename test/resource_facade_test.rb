# frozen_string_literal: true

require 'test_helper'

class ResourceFacadeTest < Minitest::Test
  def setup
    @context = RubyLLM.context do |config|
      config.voyage_api_key = 'test-key'
    end
  end

  def test_rerank_facade
    stub_request(:post, 'https://api.voyageai.com/v1/rerank').to_return(
      status: 200,
      headers: { 'Content-Type' => 'application/json' },
      body: { data: [{ index: 0, relevance_score: 0.9 }], model: 'rerank-2.5-lite' }.to_json
    )

    result = RubyLLM::Voyage.rerank(query: 'ruby', documents: ['rails'], context: @context)

    assert_instance_of RubyLLM::Voyage::Reranking, result
  end

  def test_contextualized_embedding_facade
    stub_request(:post, 'https://api.voyageai.com/v1/contextualizedembeddings').to_return(
      status: 200,
      headers: { 'Content-Type' => 'application/json' },
      body: {
        data: [{ index: 0, data: [{ index: 0, embedding: [0.1], text: 'chunk' }] }],
        model: 'voyage-context-4'
      }.to_json
    )

    result = RubyLLM::Voyage.contextualized_embed([['chunk']], context: @context)

    assert_instance_of RubyLLM::Voyage::ContextualizedEmbedding, result
  end

  def test_file_facades
    stub_request(:get, 'https://api.voyageai.com/v1/files?limit=1').to_return(
      status: 200,
      headers: { 'Content-Type' => 'application/json' },
      body: { data: [], has_more: false }.to_json
    )

    page = RubyLLM::Voyage.list_files(limit: 1, context: @context)

    assert_instance_of RubyLLM::Voyage::Page, page
    assert_empty page.data
  end

  def test_ruby_llm_style_file_aliases
    stub_request(:get, 'https://api.voyageai.com/v1/files/file-1').to_return(
      status: 200,
      headers: { 'Content-Type' => 'application/json' },
      body: { object: 'file', id: 'file-1', filename: 'requests.jsonl' }.to_json
    )
    stub_request(:get, 'https://api.voyageai.com/v1/files/file-1/content').to_return(
      status: 200, headers: { 'Content-Type' => 'text/plain' }, body: "result\n"
    )

    assert_equal 'file-1', RubyLLM::Voyage.find_file('file-1', context: @context).id
    assert_equal "result\n", RubyLLM::Voyage.download_file('file-1', context: @context)
  end
end
