# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module Channel::Filter::FollowUpCheck

  # Svitim pro tebe (fork, Filip 9. 12. 2026): navazani (follow-up) jen v ramci skupiny, kam mail
  #   prisel, pokud jde o osobni skupinu (Filip – osobní, Tom – osobní). Jinak by se Tomova kopie
  #   mailu od Filipa ([Ticket#…] v predmetu) prilepila k Filipovu osobnimu ticketu a Tom by ji
  #   nevidel (a naopak). Kdyz navazany ticket patri do jine skupiny a aspon jedna z nich je
  #   osobni, hleda se stejne vlakno (References / In-Reply-To) jen ve skupine kanalu; nenajde-li
  #   se, vznikne novy ticket.
  def self.run(channel, mail, transaction_params)
    return true if svitim_uz_ve_skupine(channel, mail)

    vysledek = run_zammad(channel, mail, transaction_params)
    svitim_jen_ve_skupine(channel, mail)
    vysledek
  end

  # Svitim (Filip 9. 12. 2026): stejny mail (Message-ID) dorazeny do vice schranek teze skupiny
  #   (ruml@, martinek@, petra@, sarka@, info@ -> Podpora) = jen jeden ticket. Kdyz uz clanek se
  #   stejnym Message-ID ve skupine je (i nase odeslana odpoved), dalsi kopie se zahodi.
  #   V jine skupine (osobni) se kopie zalozi -- kazdy ma svou.
  def self.svitim_uz_ve_skupine(channel, mail)
    return false if mail[:message_id].blank?

    skupina_id = (mail[:'x-zammad-ticket-group_id'].presence || channel.try(:[], :group_id)).to_i
    return false if skupina_id.zero?

    md5 = Digest::MD5.hexdigest(mail[:message_id].to_s)
    return false if !Ticket::Article.joins(:ticket).exists?(message_id_md5: md5, tickets: { group_id: skupina_id })

    Rails.logger.info { "Svitim: mail #{mail[:message_id]} uz ve skupine #{skupina_id} je -- kopie z dalsi schranky se nezaklada." }
    mail[:'x-zammad-ignore'] = true
    true
  end

  def self.svitim_osobni?(group)
    group.present? && group.name.to_s.match?(%r{osobní}i)
  end

  def self.svitim_jen_ve_skupine(channel, mail)
    return if mail[:'x-zammad-ticket-id'].blank?

    skupina_id = (mail[:'x-zammad-ticket-group_id'].presence || channel.try(:[], :group_id)).to_i
    return if skupina_id.zero?

    ticket = Ticket.find_by(id: mail[:'x-zammad-ticket-id'])
    return if !ticket || ticket.group_id == skupina_id
    return if !svitim_osobni?(ticket.group) && !svitim_osobni?(Group.lookup(id: skupina_id))

    vlastni = mail_references(mail).split(%r{\s+}).filter_map do |message_id|
      Ticket::Article.joins(:ticket)
        .where(message_id_md5: Digest::MD5.hexdigest(message_id), tickets: { group_id: skupina_id })
        .reorder('ticket_articles.created_at DESC, ticket_articles.id DESC').first&.ticket_id
    end.first
    Rails.logger.info { "Svitim: follow-up do ticketu ##{ticket.number} v cizi skupine zrusen, #{vlastni ? "navazano na #{vlastni}" : 'novy ticket'}." }
    if vlastni
      mail[:'x-zammad-ticket-id'] = vlastni
    else
      mail.delete(:'x-zammad-ticket-id')
    end
  end

  def self.run_zammad(_channel, mail, _transaction_params)

    return if mail[:'x-zammad-ticket-id']

    # get ticket# from subject
    ticket = Ticket::Number.check(mail[:subject])
    if ticket
      Rails.logger.debug { "Follow-up for '##{ticket.number}' in subject." }
      mail[:'x-zammad-ticket-id'] = ticket.id
      return true
    end

    setting = Setting.get('postmaster_follow_up_search_in') || []

    # get ticket# from body
    if setting.include?('body')
      body = mail[:body]
      body = body.html2text if mail[:content_type] == 'text/html'

      ticket = Ticket::Number.check(body)
      if ticket
        Rails.logger.debug { "Follow-up for '##{ticket.number}' in body." }
        mail[:'x-zammad-ticket-id'] = ticket.id
        return true
      end
    end

    # get ticket# from attachment
    if setting.include?('attachment') && mail[:attachments]
      mail[:attachments].each do |attachment|
        next if attachment[:data].blank?
        next if attachment[:preferences].blank?
        next if attachment[:preferences]['Mime-Type'].blank?

        if %r{text/html}i.match?(attachment[:preferences]['Mime-Type'])
          begin
            ticket = Ticket::Number.check(attachment[:data].html2text)
          rescue => e
            Rails.logger.error e
          end
        end

        if %r{text/plain}i.match?(attachment[:preferences]['Mime-Type'])
          begin
            ticket = Ticket::Number.check(attachment[:data])
          rescue => e
            Rails.logger.error e
          end
        end

        next if !ticket

        Rails.logger.debug { "Follow-up for '##{ticket.number}' in attachment." }
        mail[:'x-zammad-ticket-id'] = ticket.id
        return true
      end
    end

    # get ticket# from references
    return true if (setting.include?('references') || (mail[:'x-zammad-is-auto-response'] == true || Setting.get('ticket_hook_position') == 'none')) && follow_up_by_md5(mail)

    # get ticket# from references current email has same subject as initial article
    if setting.include?('subject_references') && mail[:subject].present?

      # get all references 'References' + 'In-Reply-To'
      references = ''
      if mail[:references]
        references += mail[:references]
      end
      if mail[:'in-reply-to']
        if references != ''
          references += ' '
        end
        references += mail[:'in-reply-to']
      end
      if references != ''
        message_ids = references.split(%r{\s+})
        message_ids.each do |message_id|
          message_id_md5 = Digest::MD5.hexdigest(message_id)
          article = Ticket::Article.where(message_id_md5: message_id_md5).reorder('created_at DESC, id DESC').limit(1).first
          next if !article

          ticket = article.ticket
          next if !ticket

          article_first = ticket.articles.first
          next if !article_first

          # remove leading "..:\s", "...:\s", "..[\d+]:\s" and "...[\d+]:\s" e. g. "Re: ", "Re[5]: ", "Fwd: " or "Fwd[5]: "
          subject_to_check = mail[:subject]
          subject_to_check.gsub!(%r{^(.{1,3}(\[\d+\])?:\s+)+}, '')

          # if subject is different, it's no followup
          next if subject_to_check != article_first.subject

          Rails.logger.debug { "Follow-up for '##{article.ticket.number}' in references with same subject as inital article." }
          mail[:'x-zammad-ticket-id'] = article_first.ticket_id
          return true
        end
      end
    end

    true
  end

  def self.mail_references(mail)
    references = []
    %i[references in-reply-to].each do |key|
      next if mail[key].blank?

      references.push(mail[key])
    end
    references.join(' ')
  end

  def self.message_id_article(message_id)
    message_id_md5 = Digest::MD5.hexdigest(message_id)
    Ticket::Article.where(message_id_md5: message_id_md5).reorder('created_at DESC, id DESC').limit(1).first
  end

  def self.follow_up_by_md5(mail)
    return if mail[:'x-zammad-ticket-id']

    mail_references(mail).split(%r{\s+}).each do |message_id|
      article = message_id_article(message_id)
      next if article.blank?

      Rails.logger.debug { "Follow up for '##{article.ticket.number}' in references." }
      mail[:'x-zammad-ticket-id'] = article.ticket_id
      return true
    end
  end
end
