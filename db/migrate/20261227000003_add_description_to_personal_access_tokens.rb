# frozen_string_literal: true

class AddDescriptionToPersonalAccessTokens < ActiveRecord::Migration[8.0]
  def change
    add_column :personal_access_tokens, :description, :text
  end
end
