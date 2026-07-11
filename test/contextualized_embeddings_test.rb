# frozen_string_literal: true

require 'test_helper'

class ContextualizedEmbeddingsTest < Minitest::Test
  ENDPOINT = 'https://api.voyageai.com/v1/contextualizedembeddings'

  def test_embeds_prechunked_documents_and_preserves_grouping
    request = stub_request(:post, ENDPOINT)
              .with(
                body: {
                  inputs: [['intro', 'sso instructions']],
                  model: 'voyage-context-4',
                  input_type: 'document',
                  output_dimension: 256,
                  output_dtype: 'float'
                }.to_json
              )
              .to_return(
                status: 200,
                headers: { 'Content-Type' => 'application/json' },
                body: contextualized_body
              )
    provider = RubyLLM::Providers::Voyage.new(build_config)

    result = provider.contextualized_embed(
      [['intro', 'sso instructions']], model: 'voyage-context-4', input_type: :document,
                                       dimensions: 256, output_dtype: :float
    )

    assert_requested request
    assert_instance_of RubyLLM::Voyage::ContextualizedEmbedding, result
    assert_equal 1, result.results.length
    assert_equal 2, result.results.first.chunks.length
    assert_equal 'sso instructions', result.results.first.chunks.last.text
    assert_equal [0.3, 0.4], result.results.first.chunks.last.embedding
    assert_equal 4, result.input_tokens
  end

  def test_sends_auto_chunking_options
    request = stub_request(:post, ENDPOINT)
              .with(
                body: {
                  inputs: ['a full document'], model: 'voyage-context-4', input_type: 'document',
                  enable_auto_chunking: true, chunk_size: 512, chunk_overlap: 32
                }.to_json
              )
              .to_return(status: 200, headers: { 'Content-Type' => 'application/json' }, body: contextualized_body)

    RubyLLM::Providers::Voyage.new(build_config).contextualized_embed(
      ['a full document'], model: 'voyage-context-4', input_type: :document,
                           auto_chunk: true, chunk_size: 512, chunk_overlap: 32
    )

    assert_requested request
  end

  def test_decodes_contextualized_base64_vectors
    encoded = [[-128, 127].pack('c*')].pack('m0')
    body = {
      data: [{ index: 0, data: [{ index: 0, embedding: encoded, text: 'chunk' }] }],
      model: 'voyage-context-4', usage: { total_tokens: 1 }
    }.to_json
    stub_request(:post, ENDPOINT).to_return(
      status: 200, headers: { 'Content-Type' => 'application/json' }, body: body
    )

    result = RubyLLM::Providers::Voyage.new(build_config).contextualized_embed(
      [['chunk']], model: 'voyage-context-4', output_dtype: :int8, encoding_format: :base64
    )

    assert_equal [-128, 127], result.results.first.chunks.first.embedding
  end

  def test_contextualized_embeddings_use_the_configured_output_dimension
    request = stub_request(:post, ENDPOINT)
              .with(body: hash_including('output_dimension' => 512))
              .to_return(status: 200, headers: { 'Content-Type' => 'application/json' }, body: contextualized_body)

    RubyLLM::Providers::Voyage.new(build_config(voyage_default_output_dimension: 512)).contextualized_embed(
      [['chunk']], model: 'voyage-context-4'
    )

    assert_requested request
  end

  def test_uses_contextualized_configuration_defaults
    request = stub_request(:post, ENDPOINT)
              .with(
                body: {
                  inputs: [['chunk']], model: 'voyage-context-4', input_type: 'document',
                  output_dtype: 'int8', encoding_format: 'base64'
                }.to_json
              )
              .to_return(
                status: 200,
                headers: { 'Content-Type' => 'application/json' },
                body: {
                  data: [{ index: 0, data: [{ index: 0, embedding: [[1].pack('c*')].pack('m0') }] }]
                }.to_json
              )
    provider = RubyLLM::Providers::Voyage.new(
      build_config(voyage_default_input_type: :document, voyage_default_output_dtype: :int8,
                   voyage_default_encoding_format: :base64)
    )

    result = provider.contextualized_embed([['chunk']], model: 'voyage-context-4')

    assert_requested request
    assert_equal [1], result.results.first.chunks.first.embedding
  end

  private

  def contextualized_body
    {
      data: [{
        index: 0,
        data: [
          { index: 0, embedding: [0.1, 0.2], text: 'intro' },
          { index: 1, embedding: [0.3, 0.4], text: 'sso instructions' }
        ]
      }],
      model: 'voyage-context-4', usage: { total_tokens: 4 }, chunker_version: '1.0.0'
    }.to_json
  end
end
