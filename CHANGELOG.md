# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-07-11

### Added

- Voyage text embedding provider for RubyLLM 1.16, covering single and batch
  inputs, query and document input types, truncation control, flexible
  dimensions, quantized output types, and Base64 decoding.
- `RubyLLM::Voyage.embed_query` and `RubyLLM::Voyage.embed_documents` for the
  two sides of retrieval, with `input_type` fixed per method.
- `RubyLLM::Voyage.embed` facade for request-level Voyage options, falling
  back to `config.default_embedding_model` when `model:` is omitted.
- Reranking via `RubyLLM::Voyage.rerank`, with `Reranking#reorder` to map
  results back onto the original candidate collection.
- Contextualized chunk embeddings via
  `RubyLLM::Voyage.contextualized_embed`, including server-side auto
  chunking.
- Files API support: upload, retrieve, list, download, and bulk delete, with
  `find_file` and `download_file` aliases matching RubyLLM's provider file
  naming. Downloads follow signed-URL redirects without forwarding the API
  key and reject non-HTTPS redirects.
- Public `VectorDecoder` for decoding Base64 embeddings out of batch result
  files.
- Configurable request defaults: `voyage_default_input_type`,
  `voyage_default_truncation`, `voyage_default_output_dimension`,
  `voyage_default_output_dtype`, and `voyage_default_encoding_format`.
- Fail-fast `ArgumentError` for nil or empty inputs before any network
  request.
- Instrumentation events for embeddings, reranking, and contextualized
  embeddings with result, response model, and token usage.
- Offline unit and HTTP contract tests, opt-in live API tests, and CI
  coverage for Ruby 3.1 through 4.0.
- Trusted-publishing release workflow, SHA-pinned GitHub Actions, and
  contributor, security, and release documentation.

[Unreleased]: https://github.com/dinsley/ruby_llm-voyage/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/dinsley/ruby_llm-voyage/releases/tag/v0.1.0
