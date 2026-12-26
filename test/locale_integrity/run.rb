# frozen_string_literal: true

# Runs every locale-integrity test file.
#
# The files are required explicitly rather than discovered, because discovery
# here means `bin/rails test`, and that boots the application and needs a
# database. This invariant must run with neither: it is what lets CI gate a
# translation-only pull request before any schema exists. Plain `ruby` plus an
# explicit require list keeps it at that level.
#
#   ruby test/locale_integrity/run.rb

Dir.glob(File.join(__dir__, '*_test.rb')).sort.each { |file| require file }
