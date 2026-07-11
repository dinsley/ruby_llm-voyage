# frozen_string_literal: true

require 'test_helper'
require 'tempfile'

# The shared test helper blocks all real HTTP traffic. This file is loaded only
# by the explicit test:live task, so allow the Voyage API while continuing to
# reject accidental requests to every other host.
WebMock.disable_net_connect!(allow: 'api.voyageai.com')

class VoyageLiveTest < Minitest::Test
  MODEL = ENV.fetch('VOYAGE_LIVE_MODEL', 'voyage-4-lite')
  EXTRA_MODELS = ENV.fetch('VOYAGE_LIVE_MODELS', '').split(',').map(&:strip).reject(&:empty?).freeze
  FLEXIBLE_DIMENSIONS = [256, 512, 1024, 2048].freeze
  OUTPUT_DTYPES = %w[float int8 uint8 binary ubinary].freeze

  def setup
    api_key = ENV.fetch('VOYAGE_API_KEY', nil)
    skip 'Set VOYAGE_API_KEY to run live Voyage tests' if api_key.nil? || api_key.empty?

    RubyLLM.configure do |config|
      config.voyage_api_key = api_key
    end
  end

  def test_ruby_llm_convention_supports_single_and_batch_inputs
    single = RubyLLM.embed(
      'Ruby is a programming language.',
      model: MODEL,
      provider: :voyage
    )
    result = RubyLLM.embed(
      ['Ruby is a programming language.', 'Rails is a web framework.'],
      model: MODEL,
      provider: :voyage
    )

    assert_embedding single
    assert_kind_of Float, single.vectors.first
    assert_equal MODEL, single.model

    assert_instance_of RubyLLM::Embedding, result
    assert_equal 2, result.vectors.length
    assert(result.vectors.all? { |vector| vector.length.positive? })
    assert_operator result.input_tokens, :>, 0
  end

  def test_ruby_llm_context_applies_voyage_defaults
    context = RubyLLM.context do |config|
      config.voyage_default_input_type = :query
      config.voyage_default_truncation = false
      config.voyage_default_output_dtype = :int8
      config.voyage_default_encoding_format = :base64
    end

    result = context.embed(
      'Which Ruby framework is commonly used for web applications?',
      model: MODEL,
      provider: :voyage,
      dimensions: 256
    )

    assert_embedding result
    assert_vector result.vectors, dtype: 'int8', dimensions: 256
  end

  def test_explicit_null_options_and_single_item_batch_shape
    result = RubyLLM::Voyage.embed(
      ['Use the Voyage API defaults.'],
      model: MODEL,
      input_type: nil,
      truncation: true,
      output_dtype: nil,
      encoding_format: nil
    )

    assert_embedding result
    assert_equal 1, result.vectors.length
    assert_kind_of Array, result.vectors.first
    assert result.vectors.first.all?(Float)
  end

  def test_query_and_document_input_types
    document = live_embed('Ruby on Rails is a web application framework.', input_type: 'document')
    query = live_embed('Which framework is used to build Ruby web applications?', input_type: 'query')

    assert_vector document.vectors, dtype: 'float', dimensions: 256
    assert_vector query.vectors, dtype: 'float', dimensions: 256
    refute_equal document.vectors, query.vectors
  end

  def test_query_embedding_ranks_the_relevant_document_first
    documents = [
      'Reset a password from the profile security page.',
      'Configure SAML single sign-on by adding the identity provider metadata URL.',
      'Download billing invoices from the finance dashboard.'
    ]
    document_context = embedding_context(:document)
    query_context = embedding_context(:query)

    document_vectors = document_context.embed(
      documents,
      model: MODEL,
      provider: :voyage,
      dimensions: 512
    ).vectors
    query_vector = query_context.embed(
      'How do I set up SAML SSO with my identity provider?',
      model: MODEL,
      provider: :voyage,
      dimensions: 512
    ).vectors

    scores = document_vectors.map { |vector| cosine_similarity(query_vector, vector) }

    assert_equal 1, scores.each_with_index.max_by(&:first).last
    assert_operator scores[1], :>, scores[0]
    assert_operator scores[1], :>, scores[2]
  end

  def test_every_flexible_output_dimension
    FLEXIBLE_DIMENSIONS.each do |dimensions|
      result = live_embed('Test flexible Voyage dimensions.', dimensions: dimensions)

      assert_embedding result
      assert_vector result.vectors, dtype: 'float', dimensions: dimensions
    end
  end

  def test_every_json_output_dtype
    OUTPUT_DTYPES.each do |dtype|
      result = live_embed('Test Voyage JSON output types.', output_dtype: dtype)

      assert_embedding result
      assert_vector result.vectors, dtype: dtype, dimensions: 256
    end
  end

  def test_every_base64_output_dtype_is_decoded
    OUTPUT_DTYPES.each do |dtype|
      result = live_embed(
        'Test Voyage Base64 output types.',
        output_dtype: dtype,
        encoding_format: 'base64'
      )

      assert_embedding result
      assert_vector result.vectors, dtype: dtype, dimensions: 256
    end
  end

  def test_provider_options_override_named_options
    result = live_embed(
      'Provider options should be merged last.',
      dimensions: 256,
      provider_options: { output_dimension: 512 }
    )

    assert_vector result.vectors, dtype: 'float', dimensions: 512
  end

  def test_optional_additional_model_smoke_matrix
    skip 'Set VOYAGE_LIVE_MODELS to run additional model smoke tests' if EXTRA_MODELS.empty?

    EXTRA_MODELS.each do |model|
      result = RubyLLM.embed('Smoke test the configured Voyage model.', model: model, provider: :voyage)

      assert_instance_of RubyLLM::Embedding, result
      assert_equal model, result.model
      assert_operator result.vectors.length, :>, 0
      assert_operator result.input_tokens, :>, 0
    end
  end

  def test_live_reranking_orders_relevant_documents_first
    result = RubyLLM::Voyage.rerank(
      query: 'How do I configure SAML single sign-on?',
      documents: [
        'Reset a password from the profile page.',
        'Configure SAML SSO with identity provider metadata.',
        'Download invoices from the billing page.'
      ],
      model: 'rerank-2.5-lite',
      top_k: 2,
      return_documents: true
    )

    assert_instance_of RubyLLM::Voyage::Reranking, result
    assert_equal 1, result.results.first.index
    assert_match(/SAML SSO/, result.results.first.document)
    assert_operator result.results.first.relevance_score, :>, result.results.last.relevance_score
  end

  def test_live_contextualized_embeddings_for_prechunked_and_auto_chunked_documents
    prechunked = RubyLLM::Voyage.contextualized_embed(
      [['Account security overview.', 'Configure SAML SSO with identity provider metadata.']],
      model: 'voyage-context-4',
      input_type: :document,
      dimensions: 256
    )
    auto_chunked = RubyLLM::Voyage.contextualized_embed(
      ['Account security overview. Configure SAML SSO with identity provider metadata.'],
      model: 'voyage-context-4',
      input_type: :document,
      dimensions: 256,
      auto_chunk: true,
      chunk_size: 512,
      chunk_overlap: 0
    )

    assert_instance_of RubyLLM::Voyage::ContextualizedEmbedding, prechunked
    assert_equal 2, prechunked.results.first.chunks.length
    assert(prechunked.results.first.chunks.all? { |chunk| chunk.embedding.length == 256 })
    assert_instance_of RubyLLM::Voyage::ContextualizedEmbedding, auto_chunked
    assert_operator auto_chunked.results.first.chunks.length, :>=, 1
    assert(auto_chunked.results.first.chunks.all? { |chunk| chunk.text && chunk.embedding.length == 256 })
  end

  def test_optional_live_file_lifecycle
    skip 'Set VOYAGE_LIVE_FILES=1 to run mutating Files API tests' unless ENV.fetch('VOYAGE_LIVE_FILES', nil) == '1'

    exercise_live_file_lifecycle
  end

  private

  # Kept out of the test method so its ensure-based cleanup only runs when
  # the VOYAGE_LIVE_FILES gate is open, never on a skipped test.
  def exercise_live_file_lifecycle
    uploaded = nil
    Tempfile.create(['voyage-live', '.jsonl']) do |file|
      file.write(%({"custom_id":"live-one","body":{"input":"Ruby"}}\n))
      file.flush
      uploaded = RubyLLM::Voyage.upload_file(file.path)

      assert_equal uploaded.id, RubyLLM::Voyage.retrieve_file(uploaded.id).id
      assert_includes RubyLLM::Voyage.list_files(purpose: 'batch').data.map(&:id), uploaded.id
      WebMock.allow_net_connect!
      begin
        assert_includes RubyLLM::Voyage.file_content(uploaded.id), 'live-one'
      ensure
        WebMock.disable_net_connect!(allow: 'api.voyageai.com')
      end
    end
  ensure
    RubyLLM::Voyage.delete_files([uploaded.id]) if uploaded&.id
  end

  def live_embed(text, dimensions: 256, **options)
    RubyLLM::Voyage.embed(
      text,
      model: MODEL,
      dimensions: dimensions,
      truncation: false,
      **options
    )
  end

  def embedding_context(input_type)
    RubyLLM.context do |config|
      config.voyage_default_input_type = input_type
    end
  end

  def cosine_similarity(left, right)
    dot_product = left.zip(right).sum { |a, b| a * b }
    left_norm = Math.sqrt(left.sum { |value| value * value })
    right_norm = Math.sqrt(right.sum { |value| value * value })
    dot_product / (left_norm * right_norm)
  end

  def assert_embedding(result)
    assert_instance_of RubyLLM::Embedding, result
    assert_equal MODEL, result.model
    assert_operator result.input_tokens, :>, 0
  end

  def assert_vector(vector, dtype:, dimensions:)
    expected_length = %w[binary ubinary].include?(dtype) ? dimensions / 8 : dimensions

    assert_equal expected_length, vector.length

    case dtype
    when 'float' then assert(vector.all?(Float))
    when 'int8', 'binary' then assert_integer_range(vector, -128..127)
    when 'uint8', 'ubinary' then assert_integer_range(vector, 0..255)
    end
  end

  def assert_integer_range(vector, range)
    assert vector.all?(Integer)
    assert(vector.all? { |value| range.cover?(value) })
  end
end
