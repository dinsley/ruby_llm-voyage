# frozen_string_literal: true

require 'test_helper'

class VoyageTest < Minitest::Test
  Response = Struct.new(:body)

  class FakeConnection
    attr_reader :url, :payload

    def initialize(body)
      @body = body
    end

    def post(url, payload)
      @url = url
      @payload = payload
      Response.new(@body)
    end
  end

  def test_registers_provider_and_configuration
    assert_equal RubyLLM::Providers::Voyage, RubyLLM::Provider.resolve(:voyage)
    assert_includes RubyLLM::Configuration.options, :voyage_api_key
    assert_predicate RubyLLM::Providers::Voyage, :assume_models_exist?
  end

  def test_configures_endpoint_and_authorization
    provider = RubyLLM::Providers::Voyage.new(
      build_config(voyage_api_base: 'https://example.test/v1')
    )

    assert_equal 'https://example.test/v1', provider.api_base
    assert_equal({ 'Authorization' => 'Bearer test-key' }, provider.headers)
  end

  def test_renders_voyage_embedding_payload
    provider = RubyLLM::Providers::Voyage.new(
      build_config(
        voyage_default_input_type: 'document',
        voyage_default_truncation: false,
        voyage_default_output_dtype: 'float'
      )
    )

    payload = provider.render_embedding_payload('Ruby', model: 'voyage-4', dimensions: 512)

    assert_equal(
      {
        model: 'voyage-4',
        input: 'Ruby',
        input_type: 'document',
        truncation: false,
        output_dimension: 512,
        output_dtype: 'float'
      },
      payload
    )
  end

  def test_omits_unset_optional_parameters
    provider = RubyLLM::Providers::Voyage.new(build_config)

    assert_equal(
      { model: 'voyage-4', input: %w[Ruby Rails] },
      provider.render_embedding_payload(%w[Ruby Rails], model: 'voyage-4', dimensions: nil)
    )
  end

  def test_normalizes_symbol_options
    provider = RubyLLM::Providers::Voyage.new(build_config)

    payload = provider.render_embedding_payload(
      'Ruby',
      model: 'voyage-4',
      input_type: :query,
      output_dtype: :int8,
      encoding_format: :base64
    )

    assert_equal 'query', payload[:input_type]
    assert_equal 'int8', payload[:output_dtype]
    assert_equal 'base64', payload[:encoding_format]
  end

  def test_explicit_nil_overrides_configured_defaults
    provider = RubyLLM::Providers::Voyage.new(
      build_config(
        voyage_default_input_type: 'document',
        voyage_default_output_dtype: 'int8',
        voyage_default_encoding_format: 'base64'
      )
    )

    payload = provider.render_embedding_payload(
      'Ruby',
      model: 'voyage-4',
      input_type: nil,
      output_dtype: nil,
      encoding_format: nil
    )

    refute_includes payload, :input_type
    refute_includes payload, :output_dtype
    refute_includes payload, :encoding_format
  end

  def test_parses_single_embedding_and_usage
    provider = RubyLLM::Providers::Voyage.new(build_config)
    response = Response.new(
      {
        'data' => [{ 'embedding' => [0.1, 0.2] }],
        'model' => 'voyage-4',
        'usage' => { 'total_tokens' => 3 }
      }
    )

    embedding = provider.parse_embedding_response(response, model: 'voyage-4', text: 'Ruby')

    assert_equal [0.1, 0.2], embedding.vectors
    assert_equal 'voyage-4', embedding.model
    assert_equal 3, embedding.input_tokens
  end

  def test_preserves_batch_shape
    provider = RubyLLM::Providers::Voyage.new(build_config)
    response = Response.new(
      {
        'data' => [
          { 'embedding' => [0.1, 0.2] },
          { 'embedding' => [0.3, 0.4] }
        ],
        'usage' => { 'total_tokens' => 6 }
      }
    )

    embedding = provider.parse_embedding_response(
      response,
      model: 'voyage-4',
      text: %w[Ruby Rails]
    )

    assert_equal [[0.1, 0.2], [0.3, 0.4]], embedding.vectors
  end

  def test_embed_sends_all_request_options
    provider = RubyLLM::Providers::Voyage.new(build_config)
    connection = FakeConnection.new('data' => [{ 'embedding' => [1, 2] }])
    provider.instance_variable_set(:@connection, connection)

    provider.embed(
      'Ruby', model: 'voyage-4', dimensions: 256, input_type: 'query', truncation: false,
              output_dtype: 'int8', encoding_format: 'base64', provider_options: { custom: true }
    )

    assert_equal 'embeddings', connection.url
    refute connection.payload[:truncation]
    assert_equal 256, connection.payload[:output_dimension]
    assert_equal 'query', connection.payload[:input_type]
    assert_equal 'int8', connection.payload[:output_dtype]
    assert_equal 'base64', connection.payload[:encoding_format]
    assert connection.payload[:custom]
  end

  def test_decodes_base64_for_each_output_dtype
    provider = RubyLLM::Providers::Voyage.new(build_config)

    {
      'float' => [[1.25, -2.5].pack('e*'), [1.25, -2.5]],
      'int8' => [[-128, 127].pack('c*'), [-128, 127]],
      'uint8' => [[0, 255].pack('C*'), [0, 255]],
      'binary' => [[-1, 1].pack('c*'), [-1, 1]],
      'ubinary' => [[0, 255].pack('C*'), [0, 255]]
    }.each do |dtype, (bytes, expected)|
      response = Response.new(body: { 'data' => [{ 'embedding' => [bytes].pack('m0') }] })
      result = provider.parse_embedding_response(response, model: 'voyage-4', text: 'Ruby', output_dtype: dtype)

      assert_equal expected, result.vectors
    end
  end

  def test_decodes_base64_with_symbol_output_dtype
    provider = RubyLLM::Providers::Voyage.new(build_config)
    encoded = [[-128, 127].pack('c*')].pack('m0')
    response = Response.new({ 'data' => [{ 'embedding' => encoded }] })

    result = provider.parse_embedding_response(response, model: 'voyage-4', text: 'Ruby', output_dtype: :int8)

    assert_equal [-128, 127], result.vectors
  end

  def test_rejects_malformed_base64
    provider = RubyLLM::Providers::Voyage.new(build_config)
    response = Response.new({ 'data' => [{ 'embedding' => 'not base64!' }] })

    assert_raises(ArgumentError) do
      provider.parse_embedding_response(response, model: 'voyage-4', text: 'Ruby', output_dtype: 'float')
    end
  end

  def test_rejects_a_response_without_data
    provider = RubyLLM::Providers::Voyage.new(build_config)

    assert_raises(KeyError) do
      provider.parse_embedding_response(Response.new({}), model: 'voyage-4', text: 'Ruby')
    end
  end

  def test_request_level_facade_returns_a_ruby_llm_embedding
    provider = RubyLLM::Providers::Voyage.new(build_config)
    provider.instance_variable_set(
      :@connection,
      FakeConnection.new('data' => [{ 'embedding' => [0.5] }], 'usage' => { 'total_tokens' => 1 })
    )

    RubyLLM::Providers::Voyage.stub(:new, provider) do
      result = RubyLLM::Voyage.embed('Ruby', model: 'voyage-4', input_type: 'query')

      assert_instance_of RubyLLM::Embedding, result
      assert_equal [0.5], result.vectors
      assert_equal 1, result.input_tokens
    end
  end

  def test_facades_reject_nil_and_empty_inputs_without_a_request
    [
      -> { RubyLLM::Voyage.embed(nil, model: 'voyage-4') },
      -> { RubyLLM::Voyage.embed('', model: 'voyage-4') },
      -> { RubyLLM::Voyage.embed_documents([], model: 'voyage-4') },
      -> { RubyLLM::Voyage.rerank(query: '', documents: ['doc']) },
      -> { RubyLLM::Voyage.rerank(query: 'q', documents: []) },
      -> { RubyLLM::Voyage.contextualized_embed([]) }
    ].each do |call|
      assert_raises(ArgumentError, &call)
    end

    assert_not_requested :post, /api\.voyageai\.com/
  end

  def test_provider_options_accept_string_keys_without_duplicating_fields
    provider = RubyLLM::Providers::Voyage.new(build_config)
    connection = FakeConnection.new('data' => [{ 'embedding' => [1] }])
    provider.instance_variable_set(:@connection, connection)

    provider.embed('Ruby', model: 'voyage-4', dimensions: 256, provider_options: { 'output_dimension' => 512 })

    assert_equal 512, connection.payload[:output_dimension]
    refute connection.payload.key?('output_dimension')
  end

  def test_contextualized_chunk_inspect_summarizes_the_vector
    chunk = RubyLLM::Voyage::ContextualizedChunk.new(
      embedding: Array.new(512) { 0.123456 }, index: 3, text: 'chunk text ' * 30
    )

    assert_includes chunk.inspect, '[512 values]'
    assert_includes chunk.inspect, 'index=3'
    refute_includes chunk.inspect, '0.123456'
    assert_operator chunk.inspect.length, :<, 200
  end

  def test_embed_query_sets_the_query_input_type
    payload = capture_facade_payload do |context|
      RubyLLM::Voyage.embed_query('How do I configure SSO?', model: 'voyage-4', context: context)
    end

    assert_equal 'query', payload[:input_type]
  end

  def test_embed_documents_sets_the_document_input_type
    payload = capture_facade_payload do |context|
      RubyLLM::Voyage.embed_documents(%w[Ruby Rails], model: 'voyage-4', context: context)
    end

    assert_equal 'document', payload[:input_type]
  end

  def test_embed_sides_reject_an_explicit_input_type
    %i[embed_query embed_documents].each do |method_name|
      error = assert_raises(ArgumentError) do
        RubyLLM::Voyage.public_send(method_name, 'Ruby', model: 'voyage-4', input_type: 'document')
      end

      assert_includes error.message, method_name.to_s
    end
  end

  def test_facade_model_falls_back_to_the_default_embedding_model
    payload = capture_facade_payload(default_embedding_model: 'voyage-4-lite') do |context|
      RubyLLM::Voyage.embed_query('Ruby', context: context)
    end

    assert_equal 'voyage-4-lite', payload[:model]
  end

  def test_configured_output_dimension_applies_when_dimensions_are_omitted
    provider = RubyLLM::Providers::Voyage.new(build_config(voyage_default_output_dimension: 512))

    payload = provider.render_embedding_payload('Ruby', model: 'voyage-4')

    assert_equal 512, payload[:output_dimension]
  end

  def test_explicit_dimensions_override_the_configured_output_dimension
    provider = RubyLLM::Providers::Voyage.new(build_config(voyage_default_output_dimension: 512))

    payload = provider.render_embedding_payload('Ruby', model: 'voyage-4', dimensions: 256)

    assert_equal 256, payload[:output_dimension]
  end

  private

  def capture_facade_payload(default_embedding_model: nil, **config_overrides)
    context = RubyLLM.context do |config|
      config.voyage_api_key = 'test-key'
      config.default_embedding_model = default_embedding_model if default_embedding_model
      config_overrides.each { |key, value| config.public_send("#{key}=", value) }
    end
    payload = nil
    request = stub_request(:post, 'https://api.voyageai.com/v1/embeddings')
              .with { |req| payload = JSON.parse(req.body, symbolize_names: true) }
              .to_return(
                status: 200,
                headers: { 'Content-Type' => 'application/json' },
                body: { data: [{ embedding: [0.1] }], usage: { total_tokens: 1 } }.to_json
              )

    yield context

    assert_requested request
    payload
  end
end
