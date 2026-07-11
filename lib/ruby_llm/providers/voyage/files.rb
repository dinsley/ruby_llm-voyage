# frozen_string_literal: true

require 'uri'

module RubyLLM
  module Providers
    class Voyage
      # Voyage Files API operations.
      # @api private
      module Files
        # Maximum redirect hops followed when downloading file content.
        MAX_DOWNLOAD_REDIRECTS = 3
        private_constant :MAX_DOWNLOAD_REDIRECTS

        # Uploads one JSONL file.
        # @param path [String, Pathname]
        # @param purpose [String]
        # @return [RubyLLM::Voyage::VoyageFile]
        def upload_file(path, purpose: 'batch')
          expanded = File.expand_path(path)
          unless File.extname(expanded).casecmp?('.jsonl')
            raise ArgumentError, 'Voyage file uploads must use the .jsonl extension'
          end

          # RubyLLM's connection stack loads faraday-multipart and uses this
          # same class for its own uploads; 1.x has no public helper for it.
          part = Faraday::Multipart::FilePart.new(expanded, 'application/jsonl', File.basename(expanded))
          response = @connection.post('files', { file: part, purpose: purpose })
          parse_file(response.body)
        end

        # Retrieves file metadata.
        # @param file_id [String]
        # @return [RubyLLM::Voyage::VoyageFile]
        def retrieve_file(file_id)
          parse_file(@connection.get("files/#{escape_id(file_id)}").body)
        end

        # Lists file metadata with cursor pagination.
        # @return [RubyLLM::Voyage::Page]
        def list_files(purpose: nil, limit: nil, order: nil, after: nil)
          query = URI.encode_www_form({ purpose: purpose, limit: limit, order: order, after: after }.compact)
          path = query.empty? ? 'files' : "files?#{query}"
          parse_page(@connection.get(path).body) { |item| parse_file(item) }
        end

        # Downloads raw file content.
        # @param file_id [String]
        # @return [String]
        def file_content(file_id)
          response = @connection.get("files/#{escape_id(file_id)}/content") do |request|
            request.headers['Accept'] = 'text/plain'
          end
          return response.body unless response.status.between?(300, 399)

          download_redirect(response.headers['location'])
        end

        # Atomically deletes one or more files. Voyage treats the operation
        # as all-or-nothing and reports the outcome in a +success+ field,
        # with +error_file_ids+ available in +raw+ on failure.
        # @param file_ids [Array<String>]
        # @return [RubyLLM::Voyage::FileDeletion]
        def delete_files(file_ids)
          body = @connection.post('files/delete', { file_ids: file_ids }).body
          deleted = body.is_a?(Hash) && body.key?('success') ? body['success'] : true
          RubyLLM::Voyage::FileDeletion.new(file_ids: file_ids, deleted: deleted, raw: body)
        end

        private

        def parse_file(item)
          RubyLLM::Voyage::VoyageFile.new(
            id: item['id'], object: item['object'], purpose: item['purpose'], filename: item['filename'],
            bytes: item['bytes'], created_at: item['created_at'], expires_at: item['expires_at'], raw: item
          )
        end

        def parse_page(body, &)
          RubyLLM::Voyage::Page.new(
            data: body.fetch('data').map(&),
            first_id: body['first_id'], last_id: body['last_id'], has_more: body['has_more'], raw: body
          )
        end

        def escape_id(id)
          URI.encode_www_form_component(id.to_s)
        end

        def download_redirect(location)
          connection = download_connection

          MAX_DOWNLOAD_REDIRECTS.times do
            uri = validated_redirect_uri(location)
            response = connection.get(uri.to_s) { |request| request.headers['Accept'] = 'text/plain' }
            return response.body unless response.status.between?(300, 399)

            location = response.headers['location']
          end

          raise RubyLLM::Error, 'Voyage file download followed too many redirects'
        end

        def validated_redirect_uri(location)
          uri = URI(location.to_s)
          unless uri.is_a?(URI::HTTPS) && uri.host && !uri.userinfo
            raise RubyLLM::Error, 'Voyage returned an unsafe file download redirect'
          end

          uri
        end

        # Signed storage URLs must be fetched outside the provider connection
        # so the Voyage Authorization header is not forwarded. Uses RubyLLM's
        # own side-connection builder and honors its configured adapter and
        # timeout.
        def download_connection
          RubyLLM::Connection.basic do |faraday|
            faraday.options.timeout = @config.request_timeout
            faraday.adapter(@config.faraday_adapter || :net_http)
          end
        end
      end
    end
  end
end
