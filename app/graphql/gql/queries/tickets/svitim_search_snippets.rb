# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 1. 12. 2026): ve vysledcich hledani ukazat u ticketu kousek textu
# z nejnovejsi zpravy, kde se hledane slovo naslo -- aby slo poznat, ktery ticket to je.
# Vraci { "<internalId>" => { "text" => "…kolem nalezu…", "at" => ISO datum zpravy } }.
# Jen tickety, ktere operator smi videt (TicketPolicy#show?), nejvys 60 najednou.
module Gql::Queries
  class Tickets::SvitimSearchSnippets < BaseQuery
    description 'Svitim fork: text snippets around the search term for ticket search results.'

    argument :ticket_internal_ids, [Integer], description: 'Internal ticket IDs (max. 60)'
    argument :search, String, description: 'The search term as typed'

    type GraphQL::Types::JSON, null: false

    requires_permission 'ticket.agent'

    OPERATORY = %w[and or not to].freeze
    PRED = 70
    ZA = 150

    def resolve(ticket_internal_ids:, search:)
      slova = search.to_s.scan(%r{[[:alnum:]@._-]{3,}}).map(&:downcase).reject { |s| OPERATORY.include?(s) }.uniq.first(6)
      return {} if slova.empty?

      user = context.current_user
      podminka = slova.map { 'body ILIKE ?' }.join(' OR ')
      hodnoty = slova.map { |s| "%#{ActiveRecord::Base.sanitize_sql_like(s)}%" }

      ::Ticket.where(id: ticket_internal_ids.first(60)).each_with_object({}) do |ticket, vysledek|
        next if !TicketPolicy.new(user, ticket).show?

        clanek = ::Ticket::Article.where(ticket_id: ticket.id).where(podminka, *hodnoty).reorder(created_at: :desc).first
        next if !clanek

        text = clanek.content_type.to_s.include?('html') ? clanek.body.to_s.html2text : clanek.body.to_s
        text = text.gsub(%r{\s+}, ' ').strip
        mala = text.downcase
        pozice = slova.filter_map { |s| mala.index(s) }.min
        next if !pozice

        od = [pozice - PRED, 0].max
        kus = text[od, PRED + ZA].to_s
        kus = "…#{kus}" if od.positive?
        kus = "#{kus}…" if od + PRED + ZA < text.length
        vysledek[ticket.id.to_s] = { 'text' => kus, 'at' => clanek.created_at.iso8601 }
      end
    end
  end
end
