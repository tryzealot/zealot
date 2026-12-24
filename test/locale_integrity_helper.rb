# frozen_string_literal: true

require 'fileutils'
require 'open3'
require 'tmpdir'
require 'yaml'

# Drives bin/check-locales at its CLI seam: exit status and report text for a
# fixture locale tree. Nothing here reaches into the checker's internals, so the
# rules may be reorganised without rewriting these tests.
#
# Deliberately framework-free. The minitest files require `minitest/autorun`
# themselves, and acceptance.rb includes this module directly: loading minitest
# there would print an empty run summary after the probe's PASS/FAIL lines and
# make a green gate look like a suite that executed nothing.
module LocaleIntegrityHarness
  COMMAND = File.expand_path('../bin/check-locales', __dir__)

  def run_check(files)
    Dir.mktmpdir do |root|
      files.each { |relative, body| write(root, relative, body) }
      run_command(root)
    end
  end

  def run_command(root)
    out, err, status = Open3.capture3(COMMAND, '--locales-root', root)
    [status.exitstatus, out, err]
  end

  def write(root, relative, body)
    path = File.join(root, relative)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, body)
  end

  # A fixture YAML file for one locale, built from a plain Ruby hash.
  def tree(locale, body)
    YAML.dump({ locale => body })
  end

  # The smallest tree both locales satisfy, used as the base for mutations.
  def passing_tree
    {
      'zealot/en.yml' => tree('en', {
                                'apps' => { 'title' => 'Apps' },
                                'releases' => { 'count' => 'Apple %{count} release' }
                              }),
      'zealot/ja.yml' => tree('ja', {
                                'apps' => { 'title' => 'アプリ' },
                                'releases' => { 'count' => 'Apple %{count} リリース' }
                              })
    }
  end
end
