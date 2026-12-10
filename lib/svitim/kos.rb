# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 10. 12. 2026): koš. „Smazat“ ticket nesmaze, ale uzavre, da mu stitek
#   „smazáno“ a slozka „Smazané“ ho ukazuje 30 dni; pak ho nocni ulozena uloha (Job) smaze natrvalo.
#   Smi kazdy operator s pravem menit ticket (Podpora, vlastni osobni skupina). „Obnovit“ vrati
#   puvodni stav. Nova zprava do smazaneho ticketu (zakaznik odpovedel) ho z kose sama vrati.
module Svitim
  module Kos
    STITEK = 'smazáno'.freeze

    def self.smazany?(ticket)
      ticket.tag_list.include?(STITEK)
    end

    def self.smazat(ticket, user)
      return if smazany?(ticket)

      ticket.preferences['svitim_kos'] = { 'smazano' => Time.zone.now.iso8601, 'kdo' => user.id, 'stav_id' => ticket.state_id }
      ticket.state = ::Ticket::State.find_by!(name: 'closed')
      ticket.save!
      ::Tag.tag_add(object: 'Ticket', o_id: ticket.id, item: STITEK, created_by_id: user.id)
    end

    def self.obnovit(ticket, user_id = 1)
      return if !smazany?(ticket)

      ::Tag.tag_remove(object: 'Ticket', o_id: ticket.id, item: STITEK, created_by_id: user_id)
      puvodni = ticket.preferences.dig('svitim_kos', 'stav_id')
      ticket.preferences.delete('svitim_kos')
      ticket.state_id = puvodni if puvodni && ::Ticket::State.exists?(id: puvodni)
      ticket.save!
    end

    # Ticket::Article after_create: nova zprava (zakaznik, kolega) vrati ticket z kose
    def self.po_clanku(article)
      return if article.sender&.name == 'System'

      ticket = article.ticket
      return if !ticket || !smazany?(ticket)

      ::Tag.tag_remove(object: 'Ticket', o_id: ticket.id, item: STITEK, created_by_id: 1)
      ticket.preferences.delete('svitim_kos')
      ticket.save!
    end
  end
end
