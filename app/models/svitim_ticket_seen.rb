# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 30. 11. 2026): kdy operator ticket naposledy videl (prectene /
# neprectene v prehledech). Trvale -- na rozdil od recent_views, ktere Zammad po 3 mesicich maze.
class SvitimTicketSeen < ActiveRecord::Base # rubocop:disable Rails/ApplicationRecord
  self.table_name = 'svitim_ticket_seens'

  def self.mark(user_id, ticket_ids, at = Time.zone.now)
    rows = Array(ticket_ids).compact.uniq.map { |id| { user_id: user_id, ticket_id: id, seen_at: at } }
    upsert_all(rows, unique_by: %i[user_id ticket_id]) if rows.any?
  end

  def self.unmark(user_id, ticket_id)
    where(user_id: user_id, ticket_id: ticket_id).delete_all
  end
end
