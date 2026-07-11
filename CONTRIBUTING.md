# Contributing

Thanks for helping improve `ruby_llm-voyage`.

## Development setup

The project supports Ruby 3.1.3 through Ruby 4.0 and RubyLLM 1.x beginning
with 1.16.

```sh
git clone https://github.com/dinsley/ruby_llm-voyage.git
cd ruby_llm-voyage
bin/setup
bundle exec rake test
bundle exec rubocop
bundle exec rake yard
bundle exec rake rdoc
```

`bin/console` starts an IRB session with the gem loaded.

The default suite is network-isolated with WebMock. New behavior should have
offline coverage and must not require a Voyage API key.

## Live API tests

Live tests are manual, billable, and never run in CI:

```sh
VOYAGE_API_KEY=your-key bundle exec rake test:live
```

The live suite covers single and batch embedding, context-based defaults,
input types, retrieval ranking, every flexible dimension and output dtype,
Base64 decoding, `provider_options` precedence, reranking, and contextualized
embeddings. WebMock allows connections only to `api.voyageai.com`, so an
accidental request to any other host still fails.

The suite defaults to `voyage-4-lite`, which supports the complete
dimension/dtype matrix. Environment variables adjust what runs:

```sh
# Use a different primary model (must support flexible dimensions and dtypes)
VOYAGE_LIVE_MODEL=voyage-4 bundle exec rake test:live

# Smoke-test additional model families with their defaults
VOYAGE_LIVE_MODELS=voyage-4-large,voyage-code-3 bundle exec rake test:live

# Include the mutating Files API lifecycle test (uploads and deletes a file)
VOYAGE_LIVE_FILES=1 bundle exec rake test:live
```

Use short inputs and the default `voyage-4-lite` model unless a test
specifically requires another model. Never commit credentials, captured
authorization headers, or API responses containing private input.

## Pull requests

- Add or update tests for behavior changes.
- Update `README.md` for user-facing changes.
- Add an entry under `Unreleased` in `CHANGELOG.md`.
- Run `bundle exec rake` (tests and RuboCop) and
  `gem build ruby_llm-voyage.gemspec`.
- Add YARD/RDoc comments for public API changes and verify both documentation
  tasks complete without warnings.
- Keep live tests separate from the default suite.

## Compatibility changes

Changes to the minimum Ruby or RubyLLM version are user-facing compatibility
changes. Update the gemspec, CI matrix, the requirements note at the top of
the README, and the changelog together.
