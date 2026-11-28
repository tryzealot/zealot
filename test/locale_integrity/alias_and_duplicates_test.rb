# frozen_string_literal: true

# Symbol alias resolution, duplicate key paths and dictionary-level failures.
#
#   ruby test/locale_integrity/alias_and_duplicates_test.rb

require 'minitest/autorun'
require_relative '../locale_integrity_helper'

class LocaleAliasAndDuplicatesTest < Minitest::Test
  include LocaleIntegrityHarness

  # Builds a tree where ja's admin.apps is the alias under test. English holds
  # the same keys as plain strings, so key parity stays satisfied and only the
  # alias rule can fail. `aliases` adds intermediate hops for chain tests.
  def tree_with_alias(alias_value, aliases: {})
    en = {
      'apps' => { 'title' => 'Apps' },
      'releases' => { 'count' => 'Apple %{count} release' },
      'admin' => { 'apps' => 'Apps' }
    }
    ja = {
      'apps' => { 'title' => 'アプリ' },
      'releases' => { 'count' => 'Apple %{count} リリース' },
      'admin' => { 'apps' => alias_value }
    }

    unless aliases.empty?
      en['aliases'] = aliases.keys.to_h { |key| [key, 'Alias'] }
      ja['aliases'] = aliases
    end

    { 'zealot/en.yml' => tree('en', en), 'zealot/ja.yml' => tree('ja', ja) }
  end

  def test_broken_symbol_alias_fails
    status, _out, err = run_check(tree_with_alias(:"nowhere.title"))

    assert_equal 1, status, 'expected an unresolvable alias to fail'
    assert_includes err, 'alias'
    assert_includes err, 'admin.apps'
    assert_includes err, 'nowhere.title'
  end

  def test_resolvable_symbol_alias_passes
    status, _out, err = run_check(tree_with_alias(:"apps.title"))

    assert_equal 0, status, "expected a resolvable alias to pass, got:\n#{err}"
  end

  def test_alias_chain_resolves_like_the_i18n_backend
    files = tree_with_alias(:"aliases.first", aliases: { 'first' => :"apps.title" })

    status, _out, err = run_check(files)

    assert_equal 0, status, "expected a two-hop alias chain to pass, got:\n#{err}"
  end

  def test_broken_alias_chain_link_fails
    files = tree_with_alias(:"aliases.first", aliases: { 'first' => :"nowhere.title" })

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a chain pointing at nothing to fail'
    assert_includes err, 'admin.apps'
    assert_includes err, 'nowhere.title'
  end

  def test_alias_cycle_fails_instead_of_looping
    files = tree_with_alias(:"aliases.first", aliases: { 'first' => :"admin.apps" })

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected an alias cycle to fail'
    assert_includes err, 'admin.apps'
  end

  # The only alias in the host bundles that cannot resolve from a host file:
  # devise.passwordless.signed_in points at devise.sessions.signed_in, which
  # devise-i18n supplies. If gem lookup regresses, this fails on the real tree.
  def test_real_tree_alias_resolving_through_a_gem
    _out, err, _status = Open3.capture3(LocaleIntegrityHarness::COMMAND)

    refute_includes err, 'unresolved symbol aliases'
    refute_includes err, 'devise.passwordless.signed_in:'
  end

  def test_duplicate_key_path_fails
    files = passing_tree
    files['zealot/ja.yml'] = <<~YAML
      ja:
        apps:
          title: アプリ
          title: アプリ
        releases:
          count: Apple %{count} リリース
    YAML

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a duplicate key path to fail'
    assert_includes err, 'duplicate'
    assert_includes err, 'apps.title'
  end

  def test_duplicate_key_path_in_an_unenforced_dictionary_fails
    files = passing_tree
    files['zealot/zh-CN.yml'] = <<~YAML
      zh-CN:
        apps:
          title: 应用
          title: 应用
    YAML

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a duplicate in any shipped dictionary to fail'
    assert_includes err, 'duplicate'
    assert_includes err, 'apps.title'
  end

  def test_deleting_the_whole_enforced_bundle_fails
    files = passing_tree
    files.delete('zealot/ja.yml')

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a deleted bundle to fail instead of vacuously pass'
    assert_includes err, 'bundle missing entirely'
  end

  def test_unknown_dictionary_shape_fails_loudly
    files = { 'zealot/schema.yml' => tree('en', { 'apps' => { 'title' => 'Apps' } }) }

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected an unparseable bundle filename to fail'
    assert_includes err, 'bundle file names'
  end

  def test_malformed_yaml_fails_loudly
    files = passing_tree
    files['zealot/ja.yml'] = "ja:\n  apps:\n    title: [unclosed\n"

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a YAML syntax error to fail'
    assert_includes err, 'malformed yaml'
  end
end
