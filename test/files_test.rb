# frozen_string_literal: true

require 'test_helper'
require 'tempfile'

class FilesTest < Minitest::Test
  FILES_ENDPOINT = 'https://api.voyageai.com/v1/files'

  def test_uploads_jsonl_as_multipart
    request = stub_request(:post, FILES_ENDPOINT)
              .with do |signature|
                signature.headers['Content-Type'].start_with?('multipart/form-data') &&
                  signature.body.include?('purpose') && signature.body.include?('batch') &&
                  signature.body.include?('.jsonl')
              end
              .to_return(status: 200, headers: json_headers, body: file_body.to_json)

    Tempfile.create(['requests', '.jsonl']) do |file|
      file.write(%({"custom_id":"one","body":{"input":"Ruby"}}\n))
      file.flush
      uploaded = RubyLLM::Providers::Voyage.new(build_config).upload_file(file.path)

      assert_requested request
      assert_instance_of RubyLLM::Voyage::VoyageFile, uploaded
      assert_equal 'file-123', uploaded.id
    end
  end

  def test_retrieves_lists_and_downloads_files
    provider = RubyLLM::Providers::Voyage.new(build_config)
    stub_request(:get, "#{FILES_ENDPOINT}/file-123").to_return(
      status: 200, headers: json_headers, body: file_body.to_json
    )
    stub_request(:get, "#{FILES_ENDPOINT}?limit=10&order=asc&purpose=batch").to_return(
      status: 200, headers: json_headers,
      body: { object: 'list', data: [file_body], first_id: 'file-123', last_id: 'file-123', has_more: false }.to_json
    )
    content_request = stub_request(:get, "#{FILES_ENDPOINT}/file-123/content")
                      .with(headers: { 'Accept' => 'text/plain' })
                      .to_return(status: 200, headers: { 'Content-Type' => 'text/plain' }, body: "result\n")

    assert_equal 'requests.jsonl', provider.retrieve_file('file-123').filename
    page = provider.list_files(purpose: 'batch', limit: 10, order: 'asc')

    assert_equal ['file-123'], page.data.map(&:id)
    refute page.has_more
    assert_equal "result\n", provider.file_content('file-123')
    assert_requested content_request
  end

  def test_bulk_deletes_files
    request = stub_request(:post, "#{FILES_ENDPOINT}/delete")
              .with(body: { file_ids: %w[file-1 file-2] }.to_json)
              .to_return(status: 200, headers: json_headers, body: { success: true }.to_json)

    result = RubyLLM::Providers::Voyage.new(build_config).delete_files(%w[file-1 file-2])

    assert_requested request
    assert result.deleted
    assert_equal %w[file-1 file-2], result.file_ids
  end

  def test_reports_an_unsuccessful_deletion_from_the_response_body
    stub_request(:post, "#{FILES_ENDPOINT}/delete")
      .to_return(
        status: 200, headers: json_headers,
        body: { success: false, error_file_ids: %w[file-1] }.to_json
      )

    result = RubyLLM::Providers::Voyage.new(build_config).delete_files(%w[file-1])

    refute result.deleted
    assert_equal %w[file-1], result.raw['error_file_ids']
  end

  def test_follows_https_file_content_redirect_without_forwarding_authorization
    redirect_url = 'https://signed-storage.example/result.jsonl?signature=secret'
    stub_request(:get, "#{FILES_ENDPOINT}/file-123/content").to_return(
      status: 302,
      headers: { 'Location' => redirect_url },
      body: 'redirecting'
    )
    download = stub_request(:get, redirect_url)
               .with do |request|
                 request.headers['Accept'] == 'text/plain' && !request.headers.key?('Authorization')
               end
               .to_return(status: 200, headers: { 'Content-Type' => 'text/plain' }, body: "result\n")

    content = RubyLLM::Providers::Voyage.new(build_config).file_content('file-123')

    assert_equal "result\n", content
    assert_requested download
  end

  def test_rejects_an_insecure_file_content_redirect
    stub_request(:get, "#{FILES_ENDPOINT}/file-123/content").to_return(
      status: 302,
      headers: { 'Location' => 'http://storage.example/result.jsonl' }
    )

    assert_raises(RubyLLM::Error) do
      RubyLLM::Providers::Voyage.new(build_config).file_content('file-123')
    end
  end

  def test_follows_a_chained_https_redirect
    first_hop = 'https://signed-storage.example/hop-one'
    second_hop = 'https://signed-storage.example/hop-two'
    stub_request(:get, "#{FILES_ENDPOINT}/file-123/content").to_return(
      status: 302, headers: { 'Location' => first_hop }
    )
    stub_request(:get, first_hop).to_return(status: 302, headers: { 'Location' => second_hop })
    stub_request(:get, second_hop).to_return(
      status: 200, headers: { 'Content-Type' => 'text/plain' }, body: "result\n"
    )

    assert_equal "result\n", RubyLLM::Providers::Voyage.new(build_config).file_content('file-123')
  end

  def test_rejects_an_endless_redirect_chain
    looping = 'https://signed-storage.example/loop'
    stub_request(:get, "#{FILES_ENDPOINT}/file-123/content").to_return(
      status: 302, headers: { 'Location' => looping }
    )
    stub_request(:get, looping).to_return(status: 302, headers: { 'Location' => looping })

    error = assert_raises(RubyLLM::Error) do
      RubyLLM::Providers::Voyage.new(build_config).file_content('file-123')
    end

    assert_match(/too many redirects/, error.message)
  end

  def test_rejects_an_insecure_second_redirect_hop
    first_hop = 'https://signed-storage.example/hop-one'
    stub_request(:get, "#{FILES_ENDPOINT}/file-123/content").to_return(
      status: 302, headers: { 'Location' => first_hop }
    )
    stub_request(:get, first_hop).to_return(
      status: 302, headers: { 'Location' => 'http://storage.example/result.jsonl' }
    )

    assert_raises(RubyLLM::Error) do
      RubyLLM::Providers::Voyage.new(build_config).file_content('file-123')
    end
  end

  def test_rejects_non_jsonl_uploads
    Tempfile.create(['requests', '.txt']) do |file|
      assert_raises(ArgumentError) do
        RubyLLM::Providers::Voyage.new(build_config).upload_file(file.path)
      end
    end
  end

  def test_accepts_uppercase_jsonl_extensions
    stub_request(:post, FILES_ENDPOINT).to_return(status: 200, headers: json_headers, body: file_body.to_json)

    Tempfile.create(['requests', '.JSONL']) do |file|
      file.write(%({"custom_id":"one","body":{"input":"Ruby"}}\n))
      file.flush
      uploaded = RubyLLM::Providers::Voyage.new(build_config).upload_file(file.path)

      assert_equal 'file-123', uploaded.id
    end
  end

  private

  def json_headers
    { 'Content-Type' => 'application/json' }
  end

  def file_body
    {
      object: 'file', id: 'file-123', purpose: 'batch', filename: 'requests.jsonl', bytes: 42,
      created_at: '2026-07-09T00:00:00Z', expires_at: '2026-08-08T00:00:00Z'
    }
  end
end
