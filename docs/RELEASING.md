# Releasing

Releases are published by the `Release` GitHub Actions workflow using
[RubyGems trusted publishing](https://guides.rubygems.org/trusted-publishing/).
No RubyGems API key exists anywhere; the workflow authenticates with an OIDC
token scoped to this repository, the `release.yml` workflow file, and the
`release` environment.

## One-time setup

Already done for this repository, listed for reference:

- A trusted publisher on rubygems.org for `ruby_llm-voyage` pointing at
  `dinsley/ruby_llm-voyage`, workflow `release.yml`, environment `release`.
  (The first release used a pending publisher, which expires after about
  12 hours if unused — re-register if it lapses before the first tag.)
- Private vulnerability reporting and Dependabot security updates enabled.
- Default branch protected, requiring the `CI` workflow to pass.

Optional hardening: add required reviewers to the `release` GitHub
environment so tag pushes pause for approval before publishing.

## Prepare the release

1. Confirm CI passes on every supported Ruby version.
2. Run the offline release checks:

   ```sh
   bundle exec rake
   bundle exec rake yard
   bundle exec rake rdoc
   gem build ruby_llm-voyage.gemspec
   gem specification ruby_llm-voyage-*.gem
   ```

3. Optionally run the billable live suite:

   ```sh
   VOYAGE_API_KEY=your-key bundle exec rake test:live
   ```

4. Update `RubyLLM::Voyage::VERSION` in
   `lib/ruby_llm/voyage/version.rb`.
5. Move the `CHANGELOG.md` entries under `Unreleased` into a dated version
   section and update its comparison links.
6. Commit the release changes and open a pull request.

## Publish

After the release commit is merged:

```sh
git switch main
git pull --ff-only
git tag -s vVERSION -m "ruby_llm-voyage VERSION"
git push origin vVERSION
```

The tag push triggers the `Release` workflow, which runs the test suite and
publishes the gem to RubyGems with provenance attestations. Watch it at:

```sh
gh run watch
```

Then create a GitHub release from the tag using the matching changelog
section as the release notes:

```sh
gh release create vVERSION --title "ruby_llm-voyage VERSION" --notes-file <(changelog section)
```

## Verify

```sh
gem install ruby_llm-voyage -v VERSION
ruby -e 'require "ruby_llm-voyage"; puts RubyLLM::Voyage::VERSION'
```

Confirm that the RubyGems page links to the expected source, changelog,
documentation, and issue tracker. Do not reuse or move a published version
tag; release a new patch version for corrections.

## Manual fallback

If the workflow is unavailable, a gem owner with MFA can publish manually:

```sh
bundle exec rake build
gem push pkg/ruby_llm-voyage-VERSION.gem
```
