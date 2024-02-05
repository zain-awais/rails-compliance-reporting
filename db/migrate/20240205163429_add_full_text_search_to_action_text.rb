class AddFullTextSearchToActionText < ActiveRecord::Migration[7.1]
  def up
    # Add tsvector column for full-text search on ActionText content
    execute <<-SQL
      ALTER TABLE action_text_rich_texts
      ADD COLUMN searchable_content tsvector
      GENERATED ALWAYS AS (to_tsvector('english', coalesce(body, ''))) STORED;
    SQL

    # GIN index for fast full-text search
    execute <<-SQL
      CREATE INDEX index_action_text_rich_texts_on_searchable_content
      ON action_text_rich_texts
      USING GIN (searchable_content);
    SQL
  end

  def down
    execute <<-SQL
      DROP INDEX IF EXISTS index_action_text_rich_texts_on_searchable_content;
    SQL

    execute <<-SQL
      ALTER TABLE action_text_rich_texts
      DROP COLUMN IF EXISTS searchable_content;
    SQL
  end
end
