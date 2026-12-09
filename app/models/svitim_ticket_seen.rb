# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 30. 11. 2026): kdy operator ticket naposledy videl (prectene /
# neprectene v prehledech). Trvale -- na rozdil od recent_views, ktere Zammad po 3 mesicich maze.
class SvitimTicketSeen < ActiveRecord::Base # rubocop:disable Rails/ApplicationRecord
  self.table_name = 'svitim_ticket_seens'

  def self.mark(user_id, ticket_ids, at = Time.zone.now)
    rows = Array(ticket_ids).compact.uniq.map { |id| { user_id: user_id, ticket_id: id, seen_at: at } }
    upsert_all(rows, unique_by: %i[user_id ticket_id]) if rows.any?
  end

  # Filip 9. 12. 2026: v Podpore (a kazde neosobni skupine) je prectenost SPOLECNA pro vsechny
  #   operatory -- kdo ticket otevre, je precteny pro vsechny; oznacit neprecteny = pro vsechny.
  #   V osobnich skupinach (nazev obsahuje „osobní“) ma kazdy svou.
  def self.sdilena_skupina?(group_id)
    !Group.lookup(id: group_id)&.name.to_s.match?(%r{osobní}i)
  end

  def self.unmark(user_id, ticket_id)
    ticket = Ticket.find_by(id: ticket_id)
    if ticket && sdilena_skupina?(ticket.group_id)
      where(ticket_id: ticket_id).delete_all
    else
      where(user_id: user_id, ticket_id: ticket_id).delete_all
    end
  end

  # { ticket_id => "iso" | "!iso" }; chybi = nikdy nevideny (neprecteny). „!“ = po „videno“
  # prisla nova zprava. Nova zprava: verejna, ne systemova, ne odeslana ze Zammadu (ta ma
  # delivery_status), ne od operatora samotneho; v Podpore navic jen od zakaznika (odpovedi
  # kolegu ticket neztucni), v osobni skupine i maily od kolegu (Tom -> Filip).
  def self.stav(user_id, ticket_ids)
    skupiny = Ticket.where(id: ticket_ids).pluck(:id, :group_id).to_h
    return {} if skupiny.empty?

    sdilene_skupiny = skupiny.values.uniq.select { |g| sdilena_skupina?(g) }
    sdilene, osobni = skupiny.keys.partition { |id| sdilene_skupiny.include?(skupiny[id]) }

    videno = where(user_id: user_id, ticket_id: osobni).pluck(:ticket_id, :seen_at).to_h
    videno.merge!(where(ticket_id: sdilene).group(:ticket_id).maximum(:seen_at)) if sdilene.any?
    return {} if videno.empty?

    system_id = Ticket::Article::Sender.lookup(name: 'System')&.id
    zakaznik_id = Ticket::Article::Sender.lookup(name: 'Customer')&.id
    zaklad = Ticket::Article.where(internal: false).where.not(sender_id: system_id)
      .where.not(created_by_id: user_id)
      .where('ticket_articles.preferences IS NULL OR ticket_articles.preferences NOT LIKE ?', '%delivery_status%')
    dosle = {}
    dosle.merge!(zaklad.where(ticket_id: sdilene & videno.keys, sender_id: zakaznik_id).group(:ticket_id).maximum(:created_at)) if sdilene.any?
    dosle.merge!(zaklad.where(ticket_id: osobni & videno.keys).group(:ticket_id).maximum(:created_at)) if osobni.any?

    videno.to_h { |id, at| [id, dosle[id] && dosle[id] > at ? "!#{at.iso8601}" : at.iso8601] }
  end
end
