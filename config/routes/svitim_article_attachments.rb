# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim (fork, 1. 12. 2026): vsechny prilohy zpravy jako ZIP.
Zammad::Application.routes.draw do
  scope Rails.configuration.api_path do
    get '/svitim/ticket_articles/:id/attachments_zip', to: 'svitim_article_attachments#zip'
  end
end
