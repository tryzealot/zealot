# frozen_string_literal: true

class Current < ActiveSupport::CurrentAttributes
  attribute :organization, :user, :role, :api_token
end
