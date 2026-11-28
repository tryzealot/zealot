# frozen_string_literal: true

# Key parity, plural-agnostic shape and interpolation tokens.
#
#   ruby test/locale_integrity/key_parity_test.rb

require 'minitest/autorun'
require_relative '../locale_integrity_helper'

class LocaleKeyParityTest < Minitest::Test
  include LocaleIntegrityHarness

  def test_complete_pair_passes
    status, _out, err = run_check(passing_tree)

    assert_equal 0, status, "expected a complete pair to pass, got:\n#{err}"
    assert_empty err
  end

  def test_missing_key_fails_and_names_only_that_key
    files = passing_tree
    files['zealot/ja.yml'] = tree('ja', { 'apps' => { 'title' => 'アプリ' } })

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a missing key to fail the check'
    assert_includes err, 'missing keys (ja)'
    assert_includes err, 'releases.count'
    refute_includes err, 'apps.title'
  end

  def test_extra_key_fails
    files = passing_tree
    files['zealot/ja.yml'] = tree('ja', {
                                    'apps' => { 'title' => 'アプリ' },
                                    'releases' => { 'count' => 'Apple %{count} リリース' },
                                    'organizations' => { 'title' => '組織' }
                                  })

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a locale-only key to fail key parity'
    assert_includes err, 'extra keys (ja)'
    assert_includes err, 'organizations.title'
  end

  def test_source_debt_key_is_allowed
    # A key that ja and zh-CN both define but English never added means English
    # is the file missing it, not ja inventing drift. Ticket #83 explicitly
    # leaves those thirteen model names alone.
    files = passing_tree
    files['zealot/zh-CN.yml'] = tree('zh-CN', {
                                       'apps' => { 'title' => '应用' },
                                       'activerecord' => { 'models' => { 'app' => '应用' } }
                                     })
    files['zealot/ja.yml'] = tree('ja', {
                                    'apps' => { 'title' => 'アプリ' },
                                    'releases' => { 'count' => 'Apple %{count} リリース' },
                                    'activerecord' => { 'models' => { 'app' => 'アプリ' } }
                                  })

    status, _out, err = run_check(files)

    assert_equal 0, status, "expected a key another locale defines to pass, got:\n#{err}"
  end

  def test_unenforced_locale_is_not_checked_for_parity
    files = passing_tree
    files['zealot/zh-CN.yml'] = tree('zh-CN', { 'apps' => { 'title' => '应用' } })

    status, _out, err = run_check(files)

    assert_equal 0, status, "expected zh-CN parity not to be enforced, got:\n#{err}"
  end

  def test_plural_scalar_with_count_satisfies_source_pair
    files = {
      'zealot/en.yml' => tree('en', {
                                'releases' => { 'count' => { 'one' => '%{count} release',
                                                            'other' => '%{count} releases' } }
                              }),
      'zealot/ja.yml' => tree('ja', { 'releases' => { 'count' => '%{count} リリース' } })
    }

    status, _out, err = run_check(files)

    assert_equal 0, status, "expected a plural scalar with %{count} to pass, got:\n#{err}"
  end

  def test_plural_scalar_dropping_count_fails
    files = {
      'zealot/en.yml' => tree('en', {
                                'releases' => { 'count' => { 'one' => '%{count} release',
                                                            'other' => '%{count} releases' } }
                              }),
      'zealot/ja.yml' => tree('ja', { 'releases' => { 'count' => 'リリース' } })
    }

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a scalar that dropped %{count} to fail'
    assert_includes err, 'releases.count'
  end

  def test_broken_interpolation_token_fails
    files = passing_tree
    files['zealot/ja.yml'] = tree('ja', {
                                    'apps' => { 'title' => 'アプリ' },
                                    'releases' => { 'count' => 'Apple %{naem} リリース' }
                                  })

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a broken interpolation token to fail'
    assert_includes err, 'interpolation'
    assert_includes err, 'releases.count'
  end

  def test_scalar_source_answered_by_a_plural_hash_fails
    # Views call t('apps.title') with no count, so a plural hash renders as the
    # literal hash inspect string. It is not a shape mismatch a token check sees.
    files = passing_tree
    files['zealot/ja.yml'] = tree('ja', {
                                    'apps' => { 'title' => { 'one' => 'アプリ', 'other' => 'アプリ' } },
                                    'releases' => { 'count' => 'Apple %{count} リリース' }
                                  })

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a plural hash answering a scalar to fail'
    assert_includes err, 'plural'
    assert_includes err, 'apps.title'
  end

  def test_plural_hash_answering_a_plural_hash_with_extra_form_fails
    files = {
      'zealot/en.yml' => tree('en', {
                                'releases' => { 'count' => { 'one' => '%{count} release',
                                                            'other' => '%{count} releases' } }
                              }),
      'zealot/ja.yml' => tree('ja', {
                                'releases' => { 'count' => { 'other' => '%{count} リリース' } }
                              })
    }

    status, _out, err = run_check(files)

    assert_equal 1, status, 'expected a missing plural form to fail'
    assert_includes err, 'plural'
    assert_includes err, 'releases.count'
  end
end
