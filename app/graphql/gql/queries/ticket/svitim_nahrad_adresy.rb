# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 10. 12. 2026): stare adresy zakaznika ticketu -> jeho soucasny e-mail.
#   Odpoved / „Doplnit“ bere adresaty z predchozi zpravy; kdyz operator mezitim opravil zakaznika
#   (jiny zakaznik v panelu, nebo oprava e-mailu v karte), mela by nova zprava jit na opravenou
#   adresu (Ticket#1342127: martinek@torfgroip.cz -> martinek@torfgroup.cz). Vraci { stara => nova }.
module Gql::Queries
  class Ticket::SvitimNahradAdresy < BaseQuery
    description 'Svitim fork: map former customer e-mail addresses of a ticket to the current one.'

    argument :ticket_id, GraphQL::Types::ID, loads: Gql::Types::TicketType, description: 'Ticket'

    type GraphQL::Types::JSON, null: false

    requires_permission 'ticket.agent'

    def resolve(ticket:)
      nova = ticket.customer&.email.to_s.strip.downcase
      return {} if nova.blank? || !nova.include?('@')

      stare = []
      # 1) predchozi zakaznici ticketu (zmena zakaznika v panelu)
      ::History.list('Ticket', ticket.id).each do |h|
        next if h['attribute'].to_s != 'customer' || h['id_from'].blank?

        stare << ::User.find_by(id: h['id_from'])&.email
        stare << h['value_from'] if h['value_from'].to_s.include?('@')
      end
      # 2) oprava e-mailu primo v karte zakaznika
      ::History.list('User', ticket.customer_id).each do |h|
        stare << h['value_from'] if h['attribute'].to_s == 'email'
      end
      stare.compact.map { |a| a.to_s.strip.downcase }.uniq.reject { |a| a.blank? || a == nova || !a.include?('@') }.index_with { nova }
    end
  end
end
