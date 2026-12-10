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
