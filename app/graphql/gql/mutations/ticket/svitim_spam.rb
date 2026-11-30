# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 30. 11. 2026): ikona „Spam“ v prehledu ticketu (Filip).
# Ticket se uzavre se stitkem "spam" (jde dohledat, kdyby to bylo omylem) a odesilatel se
# zablokuje pravidlem postmaster filtru (x-zammad-ignore) -- cela domena, u verejnych
# schranek (gmail, seznam…) jen konkretni adresa, at se neodriznou skutecni zakaznici.
module Gql::Mutations
  class Ticket::SvitimSpam < BaseMutation
    description 'Svitim fork: close ticket as spam and block the sender (domain or address).'

    argument :ticket_id, GraphQL::Types::ID, loads: Gql::Types::TicketType, description: 'Ticket to mark as spam'

    field :success, Boolean, null: false, description: 'Was the ticket closed as spam?'
    field :blocked, String, description: 'Blocked domain or address'

    requires_permission 'ticket.agent'

    VEREJNE_DOMENY = %w[
      gmail.com googlemail.com seznam.cz email.cz post.cz centrum.cz atlas.cz volny.cz tiscali.cz
      quick.cz azet.sk zoznam.sk centrum.sk outlook.com outlook.cz hotmail.com live.com msn.com
      yahoo.com icloud.com me.com gmx.com gmx.de gmx.net web.de proton.me protonmail.com
    ].freeze
    NASE_DOMENY = %w[svitimprotebe.cz oranzovka.cz torfgroup.cz].freeze

    def resolve(ticket:)
      Pundit.authorize(context.current_user, ticket, :update?)

      blocked = block_sender(sender_address(ticket))

      ticket.with_lock do
        ticket.state = ::Ticket::State.find_by(name: 'closed')
        ticket.save!
        ticket.tag_add('spam', context.current_user.id)
      end

      { success: true, blocked: blocked }
    end

    private

    def sender_address(ticket)
      article = ticket.articles.where(sender: ::Ticket::Article::Sender.lookup(name: 'Customer')).order(:id).first
      from = article&.from.to_s[%r{[\w.+-]+@[\w-]+(?:\.[\w-]+)+}] || ticket.customer&.email
      from.to_s.downcase.presence
    end

    def block_sender(address)
      return if address.blank?

      domain = address.split('@').last
      return if NASE_DOMENY.include?(domain)

      value = VEREJNE_DOMENY.include?(domain) ? address : "@#{domain}"
      name  = "Svitim spam: #{value}"
      return value if ::PostmasterFilter.exists?(name: name)

      ::PostmasterFilter.create!(
        name:          name,
        channel:       'email',
        active:        true,
        match:         { 'from' => { 'operator' => 'contains', 'value' => value } },
        perform:       { 'x-zammad-ignore' => { 'value' => 'true' } },
        note:          "Zablokovano ikonou Spam (#{context.current_user.fullname}, #{Time.zone.now.strftime('%-d. %-m. %Y')})",
        created_by_id: context.current_user.id,
        updated_by_id: context.current_user.id,
      )
      value
    end
  end
end
