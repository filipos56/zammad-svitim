# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 1. 12. 2026): vsechny prilohy jedne zpravy najednou jako ZIP
# (tlacitko „Stáhnout vše“ v detailu ticketu). Jen pro operatora, ktery ticket smi videt.
require 'zip'

class SvitimArticleAttachmentsController < ApplicationController
  prepend_before_action :authorize!
  prepend_before_action :authentication_check

  def zip
    article = Ticket::Article.find(params[:id])
    raise Exceptions::Forbidden if !TicketPolicy.new(current_user, article.ticket).show?

    soubory = article.attachments.reject { |a| a.preferences['Content-Disposition'].to_s.start_with?('inline') && a.preferences['Content-ID'].present? }
    raise ActiveRecord::RecordNotFound if soubory.empty?

    # Svitim (8. 12. 2026): nazvy v ZIPu oznacit jako UTF-8, jinak je Windows pri rozbaleni
    #   cte v CP437/852 a z „Svítím“ udela „Sv├¡t├¡m“.
    Zip.unicode_names = true

    pouzita = Hash.new(0)
    data = Zip::OutputStream.write_buffer do |zip|
      soubory.each do |priloha|
        jmeno = priloha.filename.to_s.tr('/\\', '__').presence || "priloha-#{priloha.id}"
        pouzita[jmeno] += 1
        jmeno = jmeno.sub(%r{(\.[^.]*)?\z}) { "-#{pouzita[jmeno]}#{Regexp.last_match(1)}" } if pouzita[jmeno] > 1
        zip.put_next_entry(jmeno)
        zip.write(priloha.content)
      end
    end

    send_data(
      data.string,
      filename:    "prilohy-ticket-#{article.ticket.number}.zip",
      type:        'application/zip',
      disposition: 'attachment',
    )
  end
end
