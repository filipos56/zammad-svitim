# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 10. 12. 2026): automaticky vlastnik a „Objednávky a Comgate“.
#  - Ticket bez vlastnika: kdo z operatoru prvni odpovi, prida poznamku nebo ticket uzavre, stane
#    se vlastnikem (ticket se presune z „Nepřiřazené“ do jeho „Moje otevřené tickety“).
#  - Ticket se stitkem „objednávky a comgate“ (Comgate, objednavky e-shopu -- zakladaji se rovnou
#    uzavrene): odpoved nebo poznamka operatora ho otevre a vlastnikem udela toho, kdo psal.
# Jen pro cloveka v Zammadu (operator), nikdy pro prichozi mail (postmaster) ani system.
module Svitim
  module Vlastnik
    STITEK = 'objednávky a comgate'.freeze

    def self.operator_pro(ticket)
      return if ApplicationHandleInfo.postmaster?

      user = UserInfo.current_user_id && ::User.find_by(id: UserInfo.current_user_id)
      return if !user || user.id == 1 || !user.permissions?('ticket.agent')
      return if !user.group_access?(ticket.group_id, 'change')

      user
    end

    def self.osobni_skupina?(group_id)
      ::Group.lookup(id: group_id)&.name.to_s.match?(%r{osobní}i)
    end

    # Ticket before_validation (Filip 10. 12. 2026): v osobni skupine vybran za vlastnika kolega, ktery
    #   do ni nema pristup -> ticket se preda do Podpory (kolega ho tam uvidi, zbytek osobni posty
    #   zustava soukromy).
    def self.predat_do_podpory(ticket)
      # (11. 12. 2026) Presun do osobni skupiny (i cizi -- predani kolegovi do jeho osobni posty):
      #   vlastnikem je vzdy majitel te skupiny.
      if ticket.will_save_change_to_group_id? && osobni_skupina?(ticket.group_id)
        majitel = Svitim::Predani.majitel_skupiny(ticket.group_id)
        ticket.owner_id = majitel.id if majitel
        return
      end
      return if !ticket.will_save_change_to_owner_id? || ticket.owner_id.to_i <= 1
      return if !osobni_skupina?(ticket.group_id)

      novy = ::User.find_by(id: ticket.owner_id)
      return if !novy || novy.group_access?(ticket.group_id, 'read')

      podpora = ::Group.find_by(name: 'Podpora')
      ticket.group_id = podpora.id if podpora && novy.group_access?(podpora.id, 'read')
    end

    def self.bez_vlastnika?(ticket)
      ticket.owner_id.to_i <= 1
    end

    # Ticket before_update: uzavreni ticketu bez vlastnika
    def self.pri_zmene_ticketu(ticket)
      return if !ticket.will_save_change_to_state_id?
      return if ::Ticket::State.lookup(id: ticket.state_id)&.state_type&.name != 'closed'
      return if !bez_vlastnika?(ticket)

      user = operator_pro(ticket)
      ticket.owner_id = user.id if user
    end

    # Ticket::Article after_create: odpoved nebo poznamka operatora
    def self.po_clanku(article)
      return if article.sender&.name != 'Agent'

      ticket = article.ticket
      return if !ticket

      user = operator_pro(ticket)
      return if !user

      zmeny = {}
      zmeny[:owner_id] = user.id if bez_vlastnika?(ticket)
      if ticket.state&.state_type&.name == 'closed' && ticket.tag_list.include?(STITEK)
        zmeny[:state_id] = ::Ticket::State.find_by(name: 'open').id
        zmeny[:owner_id] = user.id
      end
      ticket.update!(zmeny) if zmeny.any?
    end
  end
end
