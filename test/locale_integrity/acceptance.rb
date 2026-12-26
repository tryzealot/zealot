# frozen_string_literal: true

# Acceptance probe for ticket #81. Builds a small fixture locale tree, breaks
# one thing at a time, and asserts the report names exactly that break.
#
# It never touches config/locales: a probe on a live key would mean a translator
# editing one string can turn CI red, and a probe that copies the real tree would
# need its own baseline vocabulary to stay readable. Every key here belongs to
# this fixture, so the only thing under test is the check.
#
#   ruby test/locale_integrity/acceptance.rb

require_relative '../locale_integrity_helper'

class AcceptanceProbe
  include LocaleIntegrityHarness

  def run
    assert_fixture_is_green
    probe('deleted ja key', ['missing keys: acceptance.greeting']) do |files|
      edit(files, 'zealot/ja.yml') { |text| text.sub(/^    greeting: こんにちは\n/, '') }
    end
    probe('broken %{} token in ja', ['interpolation tokens: acceptance.release_count']) do |files|
      edit(files, 'zealot/ja.yml') { |text| text.sub('%{count} リリース', '%{cont} リリース') }
    end
    probe('broken alias in ja', ['unresolved symbol aliases: acceptance.alias_link: ' \
                                 ':"acceptance.alias_missing" does not resolve in ja']) do |files|
      edit(files, 'zealot/ja.yml') { |text| text.sub('alias_link: リンク', "alias_link: :'acceptance.alias_missing'") }
    end
    probe('duplicate key path in en', ['duplicate key paths: zealot/en.yml:5: en.acceptance.greeting']) do |files|
      edit(files, 'zealot/en.yml') do |text|
        text.sub(/^    greeting: Hello\n/) { |line| "#{line}    greeting: Hello again\n" }
      end
    end
    probe('bundle missing entirely', ['missing bundles: bundle missing entirely']) do |files|
      files.delete('zealot/ja.yml')
    end
    puts 'all acceptance probes pass'
  end

  private

  # A tree owned entirely by this probe. Both locales carry the same keys, and
  # the English plural pair is answered by Japanese with a scalar, the shape
  # Japanese actually uses.
  def fixture_tree
    {
      'zealot/en.yml' => tree('en', {
                                'acceptance' => {
                                  'greeting' => 'Hello',
                                  'release_count' => { 'one' => 'One %{count} release',
                                                       'other' => '%{count} releases' },
                                  'alias_target' => 'Target',
                                  'alias_link' => 'Link'
                                }
                              }),
      'zealot/ja.yml' => tree('ja', {
                                'acceptance' => {
                                  'greeting' => 'こんにちは',
                                  'release_count' => '%{count} リリース',
                                  'alias_target' => 'ターゲット',
                                  'alias_link' => 'リンク'
                                }
                              })
    }
  end

  def assert_fixture_is_green
    status, _out, err = run_check(fixture_tree)
    abort "FAIL  fixture baseline is not green\n#{err}" unless status.zero? && err.strip.empty?

    puts 'baseline problems: 0'
  end

  def probe(name, expected_added)
    files = fixture_tree
    yield files

    status, _out, err = run_check(files)
    added = problems(err)
    ok = status == 1 && added.size == expected_added.size &&
         expected_added.all? { |prefix| added.any? { |actual| actual.start_with?(prefix) } }
    puts "#{ok ? 'PASS' : 'FAIL'}  #{name}  (exit #{status})"
    return if ok

    puts "        expected: #{expected_added.inspect}"
    puts "        added:    #{added.inspect}"
    exit 1
  end

  def edit(files, relative)
    updated = yield(files.fetch(relative).dup)
    raise "mutation changed nothing in #{relative}" if updated == files.fetch(relative)

    files[relative] = updated
  end

  # Parses the report back into "category: detail" pairs so a probe can assert
  # the exact delta rather than grepping for one substring. Sectioned categories
  # list one `- detail` per key under a `section (n)` heading; other categories
  # list the detail directly.
  def problems(err)
    category = nil
    err.lines.each_with_object([]) do |line, list|
      text = line.strip
      if text =~ /\A([a-z][a-z ]+?)(?: \([^)]*\))? — (\d+)\z/
        category = Regexp.last_match(1)
      elsif text =~ /\A- (.+)\z/
        list << "#{category}: #{Regexp.last_match(1).strip}"
      elsif line =~ /\A {4}\S/ && text !~ /\(\d+\)\z/ && text !~ /:\z/
        list << "#{category}: #{text}"
      end
    end
  end
end

AcceptanceProbe.new.run
