# frozen_string_literal: true

module ImmutableOwnership
  extend ActiveSupport::Concern

  class_methods do
    def immutable_ownership_keys(*attrs)
      attr_readonly(*attrs)
      validate :ownership_keys_must_remain_immutable, on: :update
      @immutable_ownership_keys = attrs.map(&:to_sym)
    end

    def immutable_ownership_key_names
      @immutable_ownership_keys || []
    end
  end

  private

  def ownership_keys_must_remain_immutable
    self.class.immutable_ownership_key_names.each do |attr|
      next unless will_save_change_to_attribute?(attr)

      errors.add(attr, :immutable, message: 'cannot be changed after creation')
    end
  end
end
