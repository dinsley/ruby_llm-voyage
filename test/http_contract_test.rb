# frozen_string_literal: true

require 'test_helper'

class HttpContractTest < Minitest::Test
  ENDPOINT = 'https://api.voyageai.com/v1/embeddings'

  def test_sends_authorized_json_and_parses_the_response
    request = stub_request(:post, ENDPOINT)
              .with(
                headers: {
                  'Authorization' => 'Bearer test-key',
                  'Content-Type' => 'application/json'
                },
                body: {
                  model: 'voyage-4',
                  input: ['Ruby'],
                  input_type: 'document',
                  truncation: false,
                  output_dimension: 256,
                  output_dtype: 'float'
                }.to_json
              )
              .to_return(
                status: 200,
                headers: { 'Content-Type' => 'application/json' },
                body: {
                  data: [{ embedding: [0.1, 0.2] }],
                  model: 'voyage-4',
                  usage: { total_tokens: 1 }
                }.to_json
              )

    provider = RubyLLM::Providers::Voyage.new(build_config)
    result = provider.embed(
      ['Ruby'],
      model: 'voyage-4',
      dimensions: 256,
      input_type: :document,
      truncation: false,
      output_dtype: :float
    )

    assert_requested request, times: 1
    assert_equal [[0.1, 0.2]], result.vectors
    assert_equal 1, result.input_tokens
  end

  def test_uses_a_custom_api_base
    endpoint = 'https://voyage-proxy.example/v1/embeddings'
    request = stub_request(:post, endpoint).to_return(
      status: 200,
      headers: { 'Content-Type' => 'application/json' },
      body: { data: [{ embedding: [0.1] }] }.to_json
    )
    provider = RubyLLM::Providers::Voyage.new(
      build_config(voyage_api_base: 'https://voyage-proxy.example/v1')
    )

    provider.embed('Ruby', model: 'voyage-4')

    assert_requested request, times: 1
  end

  def test_maps_http_errors_to_ruby_llm_errors
    {
      400 => RubyLLM::BadRequestError,
      401 => RubyLLM::UnauthorizedError,
      403 => RubyLLM::ForbiddenError,
      429 => RubyLLM::RateLimitError,
      500 => RubyLLM::ServerError,
      503 => RubyLLM::ServiceUnavailableError
    }.each do |status, error_class|
      stub_request(:post, ENDPOINT).to_return(
        status: status,
        headers: { 'Content-Type' => 'application/json' },
        body: { error: { message: "Voyage error #{status}" } }.to_json
      )
      provider = RubyLLM::Providers::Voyage.new(build_config(max_retries: 0))

      error = assert_raises(error_class) do
        provider.embed('Ruby', model: 'voyage-4')
      end

      assert_includes error.message, "Voyage error #{status}"
    end
  end
end
