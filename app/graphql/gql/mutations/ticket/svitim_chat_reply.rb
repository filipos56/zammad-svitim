# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 30. 11. 2026): rychla odpoved do chatu z mobilu (jako WhatsApp):
# napsat a odeslat bez okna odpovedi. Zalozi clanek typu "chat" od operatora; zakaznikovi
# ho do webchatu posle most (chat-most.rb), stejne jako odpoved z pocitace.
module Gql::Mutations
  class Ticket::SvitimChatReply < BaseMutation
    description 'Svitim fork: quick chat reply from the mobile composer.'

    argument :ticket_id, GraphQL::Types::ID, loads: Gql::Types::TicketType, description: 'Chat ticket'
    argument :body, String, description: 'Plain text of the reply'

    field :success, Boolean, null: false, description: 'Was the reply created?'

    requires_permission 'ticket.agent'

    def resolve(ticket:, body:)
      Pundit.authorize(context.current_user, ticket, :update?)
      text = body.to_s.strip
      return error_response({ message: __('The message is empty.') }) if text.blank?
      return error_response({ message: __('This is not a chat ticket.') }) if ticket.create_article_type&.name != 'chat'

      html = text.split(%r{\n{2,}}).map { |odstavec| "<p>#{CGI.escapeHTML(odstavec).gsub("\n", '<br>')}</p>" }.join

      ::Ticket::Article.create!(
        ticket_id:    ticket.id,
        type:         ::Ticket::Article::Type.lookup(name: 'chat'),
        sender:       ::Ticket::Article::Sender.lookup(name: 'Agent'),
        internal:     false,
        content_type: 'text/html',
        body:         html,
      )
      ticket.update!(state: ::Ticket::State.find_by(name: 'open')) if ticket.state.name == 'new'

      { success: true }
    end
  end
end
