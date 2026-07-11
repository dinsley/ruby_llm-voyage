# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'rake/testtask'
require 'rdoc/task'
require 'rubocop/rake_task'
require 'yard'
require 'yard/rake/yardoc_task'

RuboCop::RakeTask.new

RDoc::Task.new do |task|
  task.main = 'README.md'
  task.rdoc_dir = 'doc/rdoc'
  task.title = 'ruby_llm-voyage API Documentation'
  task.rdoc_files.include('README.md', 'CHANGELOG.md', 'lib/**/*.rb')
end

YARD::Rake::YardocTask.new(:yard) do |task|
  task.files = ['lib/**/*.rb']
  task.options = [
    '--markup', 'markdown',
    '--readme', 'README.md',
    '--title', 'ruby_llm-voyage API Documentation'
  ]
end

Rake::TestTask.new do |task|
  task.libs << 'test'
  task.test_files = FileList['test/**/*_test.rb'].exclude('test/live/**/*_test.rb')
end

namespace :test do
  desc 'Run opt-in tests against the live Voyage API'
  Rake::TestTask.new(:live) do |task|
    task.libs << 'test'
    task.pattern = 'test/live/**/*_test.rb'
  end
end

task default: %i[test rubocop]
