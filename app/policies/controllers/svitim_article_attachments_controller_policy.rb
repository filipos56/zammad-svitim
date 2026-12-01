# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim (fork): ZIP vsech priloh zpravy -- jen operatori; pristup k ticketu overuje controller.
class Controllers::SvitimArticleAttachmentsControllerPolicy < Controllers::ApplicationControllerPolicy
  permit! :zip, to: 'ticket.agent'
end
