# frozen_string_literal: true

class CreateSlugAliases < ActiveRecord::Migration[8.1]
  def change
    create_table :slug_aliases do |t|
      t.string :sluggable_type, null: false
      t.string :sluggable_id, null: false
      t.string :slug, null: false

      t.timestamps
    end

    add_index :slug_aliases, %i[sluggable_type slug], unique: true
    add_index :slug_aliases, %i[sluggable_type sluggable_id], name: 'index_slug_aliases_on_sluggable'
  end
end
