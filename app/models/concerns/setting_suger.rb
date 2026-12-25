# frozen_string_literal: true

module SettingSuger
  extend ActiveSupport::Concern

  def value_or_default
    Setting.send(var.to_sym)
  end

  def readonly?
    return false if var.blank?

    self.class.get_field(var.to_sym).try(:[], :readonly) === true
  end

  def editable?
    return false if readonly?
    return true if var.blank?

    current_val = value.nil? ? value_or_default : value
    return false if Setting.demo_mode && Setting.sensitive_hash?(current_val)

    true
  end

  def default?
    value == default_value
  end

  def restart_required?
    present[:restart_required]
  end

  def default_value
    present[:default]
  end

  def type
    present[:type]
  end

  def validates
    @validates ||= self.class.validators_on(var)
  end

  def present
    @present ||= self.class.get_field(var)
  end

  def params
    Setting.site_configs.find do |scope, items|
      item = items.find { |key, params| var == key }
      return item.last if item
    end

    nil
  end

  private

  def mark_restart_flag
    self.class.restart_required!
  end

  def need_restart?
    value_of(var, source: :restart_required) == true
  end

  def convert_third_party_enabled_value
    new_value = value.dup
    new_value['enabled'] = ActiveModel::Type::Boolean.new.cast(value['enabled'])
    self.value = new_value
  end

  def third_party_auth_scope?
    value_of(var, source: :scope) == :third_party_auth
  end

  def value_of(key, source:)
    scope = Setting.defined_fields
                   .select { |s| s[:key] == key }
                   .map { |s| s.respond_to?(source) ? s[source] : s[:options][source] }

    scope.any? ? scope.first : false
  end
end
