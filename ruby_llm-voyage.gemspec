# frozen_string_literal: true

require_relative 'lib/ruby_llm/voyage/version'

Gem::Specification.new do |spec|
  spec.name = 'ruby_llm-voyage'
  spec.version = RubyLLM::Voyage::VERSION
  spec.authors = ['Daniel Insley']
  spec.email = ['dan.insley@eventtemple.com']
  spec.summary = 'Voyage retrieval APIs for RubyLLM'
  spec.description = 'A RubyLLM extension for Voyage embeddings, reranking, contextualized chunks, and files.'
  spec.homepage = 'https://github.com/dinsley/ruby_llm-voyage'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.1.3'

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = "#{spec.homepage}/tree/v#{spec.version}"
  spec.metadata['changelog_uri'] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata['bug_tracker_uri'] = "#{spec.homepage}/issues"
  spec.metadata['documentation_uri'] = "https://www.rubydoc.info/gems/#{spec.name}/#{spec.version}"
  spec.metadata['allowed_push_host'] = 'https://rubygems.org'
  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.files = Dir[
    'lib/**/*',
    'docs/**/*',
    'CHANGELOG.md',
    'CONTRIBUTING.md',
    'LICENSE.txt',
    'README.md',
    'SECURITY.md'
  ]
  spec.extra_rdoc_files = %w[README.md CHANGELOG.md LICENSE.txt]
  spec.rdoc_options = ['--main', 'README.md', '--markup', 'markdown']
  spec.require_paths = ['lib']

  spec.add_dependency 'ruby_llm', '>= 1.16', '< 2.0'
end
