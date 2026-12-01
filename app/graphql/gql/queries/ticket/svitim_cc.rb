# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 1. 12. 2026): stitek „v kopii“ v detailu ticketu. True, kdyz je
# aktualni operator v posledni prichozi e-mailove zprave jen v Kopii (ne v Komu).
# Adresy operatora = jeho e-mail v Zammadu + preferences['svitim_adresy'] (dalsi schranky,
# napr. Filip: ruml@svitimprotebe.cz). Funguje pro kazdeho operatora s jeho vlastnimi adresami.
module Gql::Queries
  class Ticket::SvitimCc < BaseQuery
    description 'Svitim fork: is the current agent only in Cc of the latest incoming email?'

    argument :ticket_internal_id, Integer, description: 'Internal ticket ID'

    type Boolean, null: false

    requires_permission 'ticket.agent'

    def resolve(ticket_internal_id:)
      ticket = ::Ticket.find_by(id: ticket_internal_id)
      return false if !ticket || !TicketPolicy.new(context.current_user, ticket).show?

      user = context.current_user
      moje = ([user.email] + Array(user.preferences['svitim_adresy'])).compact.map { |a| a.to_s.strip.downcase }.compact_blank
      return false if moje.empty?

      clanek = ticket.articles
        .where(type_id: ::Ticket::Article::Type.where(name: 'email').select(:id))
        .where(sender_id: ::Ticket::Article::Sender.where(name: 'Customer').select(:id))
        .reorder(created_at: :desc).first
      return false if !clanek

      adresy = ->(pole) { pole.to_s.scan(%r{[[:alnum:]._%+\-]+@[[:alnum:].\-]+\.[[:alpha:]]{2,}}).map(&:downcase) }
      komu = adresy.call(clanek.to)
      kopie = adresy.call(clanek.cc)
      (kopie & moje).any? && (komu & moje).none?
    end
  end
end
