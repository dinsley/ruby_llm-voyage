# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- `RubyLLM::Voyage.delete_files` now reports the outcome from the API
  response's `success` field instead of always returning `true`, with
  `error_file_ids` available through `raw`.
- JSONL upload extension validation is now case-insensitive.

- `provider_options` with string keys no longer produce duplicate JSON
  request fields; keys are symbolized so `provider_options` reliably
  overrides named options.

### Changed

- Facade methods raise `ArgumentError` for nil or empty inputs instead of
  making a request Voyage will reject.
- `ContextualizedChunk#inspect` summarizes the vector instead of printing
  every value.
- `VectorDecoder` is public API for decoding Base64 embeddings out of batch
  result files.
- `find_file` and `download_file` aliases for `retrieve_file` and
  `file_content`, matching RubyLLM's provider file naming.

- File content downloads follow up to three validated HTTPS redirect hops and
  raise a `RubyLLM::Error` on longer chains.
- Reranking and contextualized embedding instrumentation events now include
  the result, response model, and input-token usage, matching embedding
  events.
- CI workflow actions are pinned to commit SHAs, permissions are scoped per
  job, checkout no longer persists credentials, and a GitHub Actions audit
  job runs actionlint and zizmor.
- Dependabot runs weekly with grouped GitHub Actions updates and update
  cooldowns.
- File content downloads now use `RubyLLM::Connection.basic` instead of a
  hand-built Faraday connection, inheriting RubyLLM's logging, error
  handling, and configured adapter; redundant Faraday requires removed.
- Base64 vectors are decoded with `String#unpack1('m0')`, removing the
  gem's reliance on the `base64` library, which is no longer a Ruby default
  gem as of Ruby 3.5.
- `bin/console` works on Ruby 3.5+ by declaring the `irb` bundled gem as a
  development dependency.

### Added

- `Reranking#reorder` maps reranked results back onto the original candidate
  collection.
- `RubyLLM::Voyage.embed_query` and `RubyLLM::Voyage.embed_documents` for the
  two sides of retrieval, with `input_type` fixed per method.
- `model:` is now optional on the `RubyLLM::Voyage.embed` facade and falls
  back to `config.default_embedding_model`.
- New `voyage_default_output_dimension` configuration option used when `dimensions:`
  is omitted, for both text and contextualized embeddings.
- `bin/setup` and `bin/console` developer scripts and a `.ruby-version` file.

## [0.1.0] - 2026-07-09

### Added

- Voyage text embedding provider for RubyLLM 1.16.
- Single and batch embedding support.
- Query and document input types, truncation, flexible dimensions,
  quantized output types, and Base64 decoding.
- Request-level Voyage embedding facade and RubyLLM context integration.
- Offline unit and HTTP contract tests plus opt-in live API tests.
- CI coverage for Ruby 3.1 through Ruby 4.0.
- Contributor, security, release, compatibility, and operational documentation.
- Repository templates, dependency update automation, and RubyGems metadata.
- Complete YARD and RDoc API documentation with CI verification.
- Live retrieval-quality, API-default, batch-shape, and optional model-matrix tests.
- Typed reranking, contextualized chunk embedding, and Files API operations.
- Secure signed-URL redirect handling for Files API downloads.

[Unreleased]: https://github.com/dinsley/ruby_llm-voyage/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/dinsley/ruby_llm-voyage/releases/tag/v0.1.0
