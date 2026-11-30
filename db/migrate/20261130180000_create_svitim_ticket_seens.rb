# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 30. 11. 2026): trvala evidence prectenych ticketu (kdy operator ticket
# naposledy videl). Drive se bralo z recent_views, jenze ty Zammad po 3 mesicich maze
# (RecentView.cleanup) -- starsi tickety by se pak ukazovaly jako neprectene, vcetne
# importovaneho archivu posty. Naplni se z dosavadnich recent_views.
class CreateSvitimTicketSeens < ActiveRecord::Migration[8.0]
  def up
    return if table_exists?(:svitim_ticket_seens)

    create_table :svitim_ticket_seens do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :ticket, null: false, foreign_key: { on_delete: :cascade }, index: true
      t.datetime :seen_at, null: false, limit: 3
    end
    add_index :svitim_ticket_seens, %i[user_id ticket_id], unique: true

    return if !Setting.exists?(name: 'system_init_done')

    object_id = ObjectLookup.by_name('Ticket').to_i
    execute <<~SQL.squish
      INSERT INTO svitim_ticket_seens (user_id, ticket_id, seen_at)
      SELECT rv.created_by_id, rv.o_id, MAX(rv.updated_at)
      FROM recent_views rv
      JOIN tickets t ON t.id = rv.o_id
      JOIN users u ON u.id = rv.created_by_id
      WHERE rv.recent_view_object_id = #{object_id}
      GROUP BY rv.created_by_id, rv.o_id
    SQL
  end

  def down
    drop_table :svitim_ticket_seens, if_exists: true
  end
end
