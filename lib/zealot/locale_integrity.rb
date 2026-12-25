# frozen_string_literal: true

require 'psych'
require 'set'
require 'yaml'

module Zealot
  # Compares locale bundles against the English source of truth.
  #
  # This is an invariant, not a behaviour: it is deliberately runnable without a
  # database and without booting Rails, so it can gate every pull request. It is
  # invoked by bin/check-locales and explained by ADR-0011.
  #
  # Five rules make the check usable for Japanese rather than noisy:
  #
  #   1. Plural siblings (zero/one/two/few/many/other) collapse into one logical
  #      key, so an English `{one:, other:}` pair and a single Japanese scalar are
  #      the same key. Japanese has one plural form.
  #   2. Interpolation tokens must match the source, because a missing %{name}
  #      prints a sentence with a hole in it. A scalar that drops %{count} where
  #      the source plural interpolates it is caught here.
  #   3. Symbol aliases resolve the way the I18n backend resolves them, so an
  #      alias that only resolves through devise-i18n keeps resolving.
  #   4. A key path defined twice in one dictionary is an error, because YAML
  #      keeps the last value and silently discards the first.
  #   5. The reverse of rule 1 is not tolerated: a plural hash may not answer a
  #      scalar source key, because the view's lookup has no count and would
  #      render the hash.
  #
  # A key only the enforced locale defines is tolerated when another shipped
  # locale defines it too: that means the source is the file missing it, not the
  # enforced locale.
  module LocaleIntegrity
    # The invariant this command enforces, declared the way ADR-0011 §4 asks for
    # it: English is the source of truth, Japanese is enforced, and adding a
    # fourth locale is one entry in ENFORCED_LOCALES.
    SOURCE_LOCALE = 'en'
    ENFORCED_LOCALES = %w[ja].freeze

    PLURAL_FORMS = %w[zero one two few many other].freeze
    INTERPOLATION = /%\{([^}]+)\}/
    LOCALE_FILE = /\A(?:(?<family>.+)\.)?(?<locale>[A-Za-z]{2,3}(?:-[A-Za-z0-9]{2,8})?)\.yml\z/

    # Conventional places a gem keeps its locale bundles. Only the two the
    # loaded gems actually use: devise, good_job and kaminari under
    # `config/locales`, devise-i18n under `rails/locales`. A speculative
    # directory that never exists is a place a bundle can hide from the check.
    GEM_LOCALE_DIRS = %w[config/locales rails/locales].freeze

    # A hash whose every key is a plural form, i.e. one pluralised entry rather
    # than a nested namespace. Japanese answers an English `{one:, other:}` pair
    # with a single scalar, so both the flattener and the shape check need the
    # same predicate.
    def self.plural_hash?(value)
      value.is_a?(Hash) && !value.empty? && (value.keys.map(&:to_s) - PLURAL_FORMS).empty?
    end

    DEFAULT_ROOT = File.expand_path('../..', __dir__)
    DEFAULT_LOCALES_ROOT = File.join(DEFAULT_ROOT, 'config', 'locales')

    class << self
      def run(argv, root: DEFAULT_ROOT, locales_root: DEFAULT_LOCALES_ROOT)
        options = parse_options(argv, locales_root)
        return options if options.is_a?(Integer)

        catalog = Catalog.new(options[:locales_root])
        problems = Checker.new(catalog, options).problems
        Reporter.new(problems, catalog, options).print
        problems.empty? ? 0 : 1
      end

      def parse_options(argv, locales_root)
        options = { locales_root: locales_root, source: SOURCE_LOCALE, enforced: ENFORCED_LOCALES }
        argv = argv.dup

        until argv.empty?
          arg = argv.shift
          case arg
          when '--help', '-h'
            puts usage
            return 0
          when /\A--enforce(?:=(.*))?\z/
            value = Regexp.last_match(1) || argv.shift
            options[:enforced] = value.to_s.split(',').map(&:strip).reject(&:empty?)
          when /\A--locales-root(?:=(.+))?\z/ then options[:locales_root] = Regexp.last_match(1) || argv.shift
          else
            warn "error: unknown argument #{arg.inspect}"
            warn usage
            return 2
          end
        end

        options
      end

      def usage
        <<~USAGE
          Usage: bin/check-locales [--enforce=LOCALES] [--locales-root=DIR]

          Validates locale bundles against the English source. No database, no Rails boot.
          English is the source of truth and is not configurable (ADR-0011).

            --enforce=a,b        Locales whose keys must match English (default: ja)
            --locales-root=DIR   Bundle tree to check (default: config/locales)
        USAGE
      end
    end

    # Everything read off disk: the entries found, duplicate key paths, and the
    # dictionaries aliases resolve against.
    class Catalog
      Entry = Struct.new(:family, :locale, :path, :tree)

      attr_reader :entries, :duplicates, :errors

      def initialize(root)
        @root = root
        @entries = []
        @duplicates = []
        @errors = []
        @logical = {}
        @dictionary = {}
        @flat = {}
        @gem_flat = {}
        load_entries
      end

      def locales
        @locales ||= @entries.map(&:locale).uniq.sort
      end

      def families
        @families ||= @entries.map(&:family).uniq.sort
      end

      def entry(family, locale)
        @entries.find { |candidate| candidate.family == family && candidate.locale == locale }
      end

      def present?(family, locale)
        !entry(family, locale).nil?
      end

      # Flattened logical keys for one entry: dotted paths with plural siblings
      # collapsed into their parent.
      def logical(family, locale)
        @logical[[family, locale]] ||= begin
          found = entry(family, locale)
          found ? flatten(found.tree) : {}
        end
      end

      # Host bundles plus gem bundles for one locale, shaped like I18n's merged
      # backend. The host wins, exactly as a load_path append does at runtime.
      def dictionary(locale)
        @dictionary[locale] ||= gem_flat(locale).merge(host_flat(locale))
      end

      private

      def load_entries
        unless File.directory?(@root)
          error('bundle', "locales root not found: #{@root}")
          return
        end

        Dir.glob(File.join(@root, '**', '*.yml')).sort.each { |path| load_entry(path) }
      end

      def load_entry(path)
        relative = path.delete_prefix("#{@root}/")
        match = LOCALE_FILE.match(File.basename(path))
        unless match
          error('filename', "#{relative}: filename does not declare a locale (expected name.<locale>.yml)")
          return
        end

        locale = match[:locale]
        family = family_name(relative, match[:family])
        if (existing = entry(family, locale))
          error('filename', "#{relative}: already defined by #{existing.path}")
          return
        end

        tree = read_tree(path, locale, relative)
        @entries << Entry.new(family, locale, relative, tree) unless tree.nil?
      end

      # zealot/en.yml => "zealot"; zealot/api.en.yml => "zealot/api";
      # simple_form/simple_form.en.yml => "simple_form"; devise/devise.views.en.yml
      # => "devise/views".
      def family_name(relative, prefix)
        segments = []
        segments.concat(File.dirname(relative).split('/')) unless File.dirname(relative) == '.'
        segments.concat(prefix.split('.')) if prefix
        segments.chunk_while { |a, b| a == b }.map(&:first).join('/')
      end

      def read_tree(path, locale, relative)
        document = Psych.parse_file(path)
        @duplicates.concat(duplicate_paths(document, relative))
        data = YAML.unsafe_load_file(path)
        data = {} unless data.is_a?(Hash)

        tree = data[locale]
        if tree.nil? && data.size == 1
          error('filename', "#{relative}: root key is #{data.keys.first.to_s.inspect} " \
                            "but the filename declares #{locale.inspect}")
          return nil
        end

        tree.is_a?(Hash) ? tree : {}
      rescue Psych::SyntaxError => e
        error('syntax', "#{relative}: invalid YAML (#{e.message})")
        nil
      end

      # Each error names the layer that failed: a file that cannot be parsed, a
      # file that is not named like a bundle, or a bundle that is missing
      # altogether. They are different fixes, so they are different categories.
      def error(category, detail)
        @errors << { category: category, detail: detail }
      end

      # A key defined twice in one mapping is silently overwritten by YAML. The
      # source of truth must not have a silent overwrite, so this walks the parse
      # tree (which still holds both nodes) rather than the loaded hash.
      def duplicate_paths(document, relative)
        found = []
        walk = lambda do |node, trail|
          case node
          when Psych::Nodes::Mapping
            seen = Set.new
            node.children.each_slice(2) do |key_node, value_node|
              next unless key_node.is_a?(Psych::Nodes::Scalar)

              name = key_node.value
              path = (trail + [name]).join('.')
              found << "#{relative}:#{key_node.start_line + 1}: #{path}" unless seen.add?(name)
              walk.call(value_node, trail + [name])
            end
          when Psych::Nodes::Sequence
            node.children.each { |child| walk.call(child, trail) }
          end
        end
        walk.call(document.root, [])
        found
      end

      def flatten(tree, prefix = nil, out = {})
        tree.each do |key, value|
          path = prefix ? "#{prefix}.#{key}" : key.to_s
          if value.is_a?(Hash) && !value.empty? && !LocaleIntegrity.plural_hash?(value)
            flatten(value, path, out)
          else
            out[path] = value
          end
        end
        out
      end

      def host_flat(locale)
        @flat[locale] ||= @entries.select { |candidate| candidate.locale == locale }
                                  .reduce({}) { |acc, candidate| acc.merge(flatten(candidate.tree)) }
      end

      def gem_flat(locale)
        @gem_flat[locale] ||= gem_locale_files(locale).reduce({}) do |acc, path|
          data = YAML.unsafe_load_file(path)
          tree = data.is_a?(Hash) ? data[locale] : nil
          tree.is_a?(Hash) ? acc.merge(flatten(tree)) : acc
        rescue Psych::SyntaxError, Errno::ENOENT
          acc
        end
      end

      def gem_locale_files(locale)
        @gem_locale_files ||= discover_gem_locale_files
        @gem_locale_files[locale] || []
      end

      def discover_gem_locale_files
        by_locale = Hash.new { |hash, key| hash[key] = [] }
        gem_paths.each do |gem_path|
          GEM_LOCALE_DIRS.each do |sub|
            dir = File.join(gem_path, sub)
            next unless File.directory?(dir)

            Dir.glob(File.join(dir, '**', '*.yml')).each do |path|
              match = LOCALE_FILE.match(File.basename(path))
              by_locale[match[:locale]] << path if match
            end
          end
        end
        by_locale
      end

      def gem_paths
        require 'bundler/setup'
        Bundler.load.specs.map(&:full_gem_path).uniq
      rescue LoadError, StandardError
        Gem::Specification.map(&:full_gem_path).uniq
      end
    end

    # Applies the rules and returns a flat problem list. Each problem carries the
    # structure the reporter needs; none of the decisions live in the reporter.
    class Checker
      def initialize(catalog, options)
        @catalog = catalog
        @source = options[:source]
        @enforced = options[:enforced]
        @problems = []
      end

      def problems
        @catalog.errors.each { |error| add(error[:category], nil, nil, error[:detail]) }
        @catalog.duplicates.each { |message| add('duplicate', nil, nil, message) }

        @catalog.entries.each { |entry| check_aliases(entry) }
        @catalog.families.each { |family| check_family(family) }
        @problems
      end

      private

      def check_family(family)
        source = @catalog.logical(family, @source)
        if source.empty?
          add('bundle', family, @source, "no #{@source} bundle, nothing to check against")
          return
        end

        @enforced.each do |locale|
          unless @catalog.present?(family, locale)
            add('bundle', family, locale, 'bundle missing entirely')
            next
          end

          target = @catalog.logical(family, locale)
          check_parity(family, locale, source, target)
          check_values(family, locale, source, target)
        end
      end

      def check_parity(family, locale, source, target)
        (source.keys - target.keys).sort.each { |key| add('missing', family, locale, key) }

        (target.keys - source.keys).sort.each do |key|
          next if written_by_another_locale?(family, locale, key)

          add('extra', family, locale, key)
        end
      end

      def written_by_another_locale?(family, locale, key)
        (@catalog.locales - [@source] - [locale]).any? do |other|
          @catalog.logical(family, other).key?(key)
        end
      end

      def check_values(family, locale, source, target)
        source.each do |key, source_value|
          next unless target.key?(key)

          target_value = target[key]
          check_shape(family, locale, key, source_value, target_value)
          check_interpolation(family, locale, key, source_value, target_value)
        end
      end

      # A locale satisfies a plural source key with the same plural hash or with a
      # single scalar. Japanese writes scalars; a naive diff would call every one
      # of them missing.
      #
      # The reverse is not tolerated: views reach a scalar source key with no
      # count, so a locale that answers with a plural hash hands I18n a hash and
      # renders its inspect string.
      def check_shape(family, locale, key, source_value, target_value)
        if LocaleIntegrity.plural_hash?(source_value)
          check_plural_shape(family, locale, key, source_value, target_value)
        elsif LocaleIntegrity.plural_hash?(target_value)
          add('plural', family, locale,
              "#{key}: source is a scalar, locale has #{plural_forms(target_value).join('/')}; " \
              'a lookup without count would render a hash')
        end
      end

      def check_plural_shape(family, locale, key, source_value, target_value)
        return unless LocaleIntegrity.plural_hash?(target_value)
        return if plural_forms(source_value) == plural_forms(target_value)

        add('plural', family, locale,
            "#{key}: source #{plural_forms(source_value).join('/')}, " \
            "locale #{plural_forms(target_value).join('/')}")
      end

      def check_interpolation(family, locale, key, source_value, target_value)
        expected = tokens(source_value)
        actual = tokens(target_value)
        return if expected == actual

        add('interpolation', family, locale,
            "#{key}: source #{format_tokens(expected)}, locale #{format_tokens(actual)}")
      end

      # A symbol alias must resolve in the same locale, from a host bundle or a
      # loaded gem, following chains the way the I18n backend does.
      def check_aliases(entry)
        dictionary = @catalog.dictionary(entry.locale)

        @catalog.logical(entry.family, entry.locale).each do |key, value|
          next unless value.is_a?(Symbol)

          target = resolve_alias(key, value, dictionary)
          next if target && dictionary.key?(target)

          add('alias', entry.family, entry.locale,
              "#{key}: #{value.inspect} does not resolve in #{entry.locale}")
        end
      end

      # Follows a chain the way I18n.translate does. A chain that revisits a key
      # returns nil: I18n would recurse forever, so there is no target to accept.
      def resolve_alias(key, value, dictionary)
        target = value.to_s
        seen = [key]

        while dictionary[target].is_a?(Symbol)
          return nil if seen.include?(target)

          seen << target
          target = dictionary[target].to_s
        end

        target
      end

      def plural_forms(value)
        value.keys.map(&:to_s).sort
      end

      def tokens(value)
        values = value.is_a?(Hash) ? value.values : [value]
        values.flat_map { |leaf| leaf.to_s.scan(INTERPOLATION).flatten }.to_set
      end

      def format_tokens(tokens)
        tokens.empty? ? 'none' : tokens.map { |token| "%{#{token}}" }.sort.join(' ')
      end

      def add(category, family, locale, detail)
        @problems << { category: category, family: family, locale: locale, detail: detail }
      end
    end

    # Groups problems so the report reads like a checklist instead of a dump.
    # Missing and extra keys are grouped by their leading section, so a whole
    # untranslated area reads as one heading rather than twenty-two lines.
    class Reporter
      ORDER = %w[syntax filename bundle duplicate alias missing extra plural interpolation].freeze
      TITLES = {
        'syntax' => 'malformed yaml',
        'filename' => 'bundle file names',
        'bundle' => 'missing bundles',
        'duplicate' => 'duplicate key paths',
        'alias' => 'unresolved symbol aliases',
        'missing' => 'missing keys',
        'extra' => 'extra keys',
        'plural' => 'plural shape',
        'interpolation' => 'interpolation tokens'
      }.freeze
      SECTIONED = %w[missing extra].freeze

      def initialize(problems, catalog, options)
        @problems = problems
        @catalog = catalog
        @options = options
      end

      def print
        return if @problems.empty?

        warn "locale-integrity: source #{@options[:source]}, enforced #{@options[:enforced].join(', ')}"
        warn ''
        ORDER.each { |category| print_category(category) }
        warn "locale-integrity: #{@problems.size} problem(s) across #{@catalog.families.size} bundle families"
      end

      private

      def print_category(category)
        selected = @problems.select { |problem| problem[:category] == category }
        return if selected.empty?

        locales = selected.map { |problem| problem[:locale] }.compact.uniq.sort
        suffix = locales.empty? ? '' : " (#{locales.join(', ')})"
        warn "#{TITLES.fetch(category)}#{suffix} — #{selected.size}"
        selected.group_by { |problem| [problem[:family], problem[:locale]] }
                .each { |heading, group| print_group(heading, group, category, locales.size > 1) }
        warn ''
      end

      def print_group((family, locale), problems, category, show_locale)
        label = [family, (locale if show_locale)].compact.join(' ')
        warn "  #{label}:" unless label.empty?

        return problems.each { |problem| warn "    #{problem[:detail]}" } unless SECTIONED.include?(category)

        problems.group_by { |problem| section_of(problem[:detail]) }
                .sort_by { |section, group| [-group.size, section] }
                .each { |section, group| print_section(section, group) }
      end

      def print_section(section, problems)
        warn "    #{section.empty? ? '(root)' : section} (#{problems.size})"
        problems.sort_by { |problem| problem[:detail] }
                .each { |problem| warn "      - #{problem[:detail]}" }
      end

      # A key at the bundle root has no section, so those collect under "(root)"
      # instead of one heading per key.
      def section_of(key)
        return '' unless key.include?('.')

        key.split('.').first.to_s
      end
    end
  end
end

if $PROGRAM_NAME == __FILE__
  exit Zealot::LocaleIntegrity.run(ARGV)
end
