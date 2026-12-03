# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 3. 12. 2026): odpovedi na pozvanky na schuzky (priloha .ics) primo
# z ticketu -- jako v Outlooku:
#   prijmout_odpoved   = ulozit do Nextcloud kalendare operatora + poslat organizatorovi „Přijato“
#   prijmout_bez       = jen ulozit do kalendare
#   odmitnout          = odstranit z kalendare (kdyz tam je) + poslat „Odmítnuto“
#   odmitnout_navrh    = jako odmitnout, organizator dostane navrh noveho casu (METHOD:COUNTER)
#   odstranit          = (zrusena schuzka, METHOD:CANCEL) jen odstranit z kalendare
# Kazdy operator ma vlastni pristup do Nextcloudu (login + heslo aplikace) v
# preferences['svitim_nextcloud'], heslo sifrovane klicem odvozenym ze secret_key_base.
# Do kalendare se uklada se SCHEDULE-AGENT=CLIENT, aby Nextcloud sam nic neposilal --
# odpoved organizatorovi posila Zammad jako normalni e-mail v ticketu (je videt v historii).
require 'net/http'
require 'resolv'

module Svitim
  module Pozvanky
    NEXTCLOUD = 'https://svit.musilda.com'.freeze
    AKCE = %w[prijmout_odpoved prijmout_bez odmitnout odmitnout_navrh odstranit].freeze

    class Chyba < StandardError; end

    module_function

    # ---------- pristup do Nextcloudu ----------
    def sifra
      klic = Rails.application.key_generator.generate_key('svitim-nextcloud-pozvanky', 32)
      ActiveSupport::MessageEncryptor.new(klic)
    end

    def ulozit_pristup(user, login, heslo)
      overit!(login, heslo)
      user.preferences['svitim_nextcloud'] = { 'login' => login.to_s.strip, 'heslo' => sifra.encrypt_and_sign(heslo.to_s.strip) }
      user.save!
    end

    def pristup(user)
      nc = user.preferences['svitim_nextcloud']
      return nil if !nc.is_a?(Hash) || nc['login'].blank? || nc['heslo'].blank?

      [nc['login'], sifra.decrypt_and_verify(nc['heslo'])]
    rescue ActiveSupport::MessageEncryptor::InvalidMessage, ActiveSupport::MessageVerifier::InvalidSignature
      nil
    end

    def dav(metoda, cesta, login, heslo, telo = nil, hlavicky = {})
      uri = URI.join(NEXTCLOUD, cesta)
      pozadavek = Net::HTTPGenericRequest.new(metoda, !telo.nil?, true, uri.request_uri,
                                              { 'Content-Type' => 'application/xml; charset=utf-8' }.merge(hlavicky))
      pozadavek.basic_auth(login, heslo)
      pozadavek.body = telo if telo
      http = Net::HTTP.new(uri.host, uri.port)
      # Nextcloud bezi na stejnem serveru: z kontejneru se jmeno svit.musilda.com preklada na
      # 127.0.1.1 (nedostupne), proto se pripojit pres branu Dockeru (hostitel), SNI zustava.
      ip = brana
      http.ipaddr = ip if ip
      http.use_ssl = uri.scheme == 'https'
      http.open_timeout = 15
      http.read_timeout = 30
      http.start { |h| h.request(pozadavek) }
    end

    def brana
      adresa_hosta = Resolv.getaddress(URI(NEXTCLOUD).host)
      return nil if !adresa_hosta.start_with?('127.')

      radek = File.readlines('/proc/net/route').find { |r| r.split[1] == '00000000' }
      return nil if !radek

      [radek.split[2]].pack('H*').unpack('C4').reverse.join('.')
    rescue StandardError
      nil
    end

    def overit!(login, heslo)
      odpoved = dav('PROPFIND', "/remote.php/dav/calendars/#{ERB::Util.url_encode(login)}/", login, heslo,
                    '<?xml version="1.0"?><d:propfind xmlns:d="DAV:"><d:prop><d:resourcetype/></d:prop></d:propfind>', 'Depth' => '0')
      raise Chyba, __('Nextcloud did not accept the login or app password.') if odpoved.code.to_i != 207
    end

    # vychozi kalendar (schedule-default-calendar-URL), jinak prvni kalendar s udalostmi
    def kalendar(login, heslo)
      telo = '<?xml version="1.0"?><d:propfind xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav"><d:prop><c:schedule-default-calendar-URL/></d:prop></d:propfind>'
      odp = dav('PROPFIND', "/remote.php/dav/principals/users/#{ERB::Util.url_encode(login)}/", login, heslo, telo, 'Depth' => '0')
      href = odp.body.to_s[%r{schedule-default-calendar-URL>\s*<d:href>([^<]+)</d:href>}i, 1]
      return href if href.present?

      telo = '<?xml version="1.0"?><d:propfind xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav"><d:prop><d:resourcetype/><c:supported-calendar-component-set/></d:prop></d:propfind>'
      odp = dav('PROPFIND', "/remote.php/dav/calendars/#{ERB::Util.url_encode(login)}/", login, heslo, telo, 'Depth' => '1')
      odp.body.to_s.scan(%r{<d:response>(.*?)</d:response>}m).map(&:first).each do |blok|
        next if !blok.include?('calendar') || blok.include?('trashbin') || blok.include?('inbox') || blok.include?('outbox')
        next if !blok.include?('VEVENT')

        return blok[%r{<d:href>([^<]+)</d:href>}, 1]
      end
      raise Chyba, __('No calendar found in Nextcloud.')
    end

    def najdi_podle_uid(kal, uid, login, heslo)
      telo = <<~XML
        <?xml version="1.0"?><c:calendar-query xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav">
        <d:prop><d:getetag/></d:prop><c:filter><c:comp-filter name="VCALENDAR"><c:comp-filter name="VEVENT">
        <c:prop-filter name="UID"><c:text-match collation="i;octet">#{CGI.escapeHTML(uid)}</c:text-match></c:prop-filter>
        </c:comp-filter></c:comp-filter></c:filter></c:calendar-query>
      XML
      odp = dav('REPORT', kal, login, heslo, telo, 'Depth' => '1')
      odp.body.to_s[%r{<d:href>([^<]+\.ics)</d:href>}, 1]
    end

    # ---------- pozvanka ----------
    def nacist(store)
      obsah = store.content.to_s.dup.force_encoding('UTF-8')
      obsah = obsah.encode('UTF-8', invalid: :replace, undef: :replace) if !obsah.valid_encoding?
      kalendare = Icalendar::Calendar.parse(obsah)
      cal = kalendare.first
      raise Chyba, __('The attachment is not a valid calendar invitation.') if !cal || cal.events.empty?

      [cal, obsah]
    end

    def text(hodnota)
      hodnota.to_s.dup.force_encoding('UTF-8').scrub
    end

    def adresa(hodnota)
      hodnota.to_s.sub(%r{\Amailto:}i, '').strip.downcase
    end

    # moje adresa v pozvance: ATTENDEE, ktery je mezi adresami operatora / komu byla zprava poslana
    def moje_adresa(cal, user, clanek)
      moje = ([user.email] + Array(user.preferences['svitim_adresy'])).compact.map { |a| a.to_s.downcase }
      prijemci = (clanek.to.to_s + ' ' + clanek.cc.to_s).scan(%r{[[:alnum:]._%+\-]+@[[:alnum:].\-]+\.[[:alpha:]]{2,}}).map(&:downcase)
      ucastnici = cal.events.first.attendee.map { |a| adresa(a) }
      ucastnici.find { |a| moje.include?(a) } || ucastnici.find { |a| prijemci.include?(a) } || moje.first
    end

    def info(store, user, clanek)
      cal, = nacist(store)
      ev = cal.events.find { |e| e.recurrence_id.blank? } || cal.events.first
      {
        'metoda'        => text(cal.ip_method).upcase.presence || 'REQUEST',
        'nazev'         => text(ev.summary),
        'od'            => ev.dtstart&.to_time&.iso8601,
        'do'            => ev.dtend&.to_time&.iso8601,
        'celyDen'       => ev.dtstart.is_a?(Icalendar::Values::Date),
        'misto'         => text(ev.location),
        'organizator'   => text(Array(ev.organizer.try(:ical_params).try(:[], 'cn')).first).presence || adresa(ev.organizer),
        'organizatorEmail' => adresa(ev.organizer),
        'opakovana'     => ev.rrule.present?,
        'mojeAdresa'    => moje_adresa(cal, user, clanek),
        'nastaveno'     => pristup(user).present?,
      }
    end

    # ---------- odpoved ----------
    def odpovedet(store, user, clanek, akce, poznamka: nil, navrh_od: nil, navrh_do: nil)
      raise Chyba, __('Unknown action.') if AKCE.exclude?(akce)

      login, heslo = pristup(user)
      raise Chyba, __('First set up access to your Nextcloud calendar.') if !login

      cal, = nacist(store)
      ev = cal.events.find { |e| e.recurrence_id.blank? } || cal.events.first
      uid = text(ev.uid)
      ja = moje_adresa(cal, user, clanek)
      kal = kalendar(login, heslo)
      existujici = najdi_podle_uid(kal, uid, login, heslo)

      case akce
      when 'prijmout_odpoved', 'prijmout_bez'
        ulozit_do_kalendare(cal, ja, kal, existujici, uid, login, heslo)
      when 'odmitnout', 'odmitnout_navrh', 'odstranit'
        odebrat_z_kalendare(cal, existujici, login, heslo) if existujici
      end

      if %w[prijmout_odpoved odmitnout odmitnout_navrh].include?(akce) && adresa(ev.organizer).present?
        poslat_odpoved(cal, ev, user, clanek, ja, akce, poznamka, navrh_od, navrh_do)
      end

      akce
    end

    def ulozit_do_kalendare(cal, ja, kal, existujici, uid, login, heslo)
      kopie = Icalendar::Calendar.parse(cal.to_ical).first
      kopie.ip_method = nil
      kopie.events.each do |e|
        e.organizer.ical_params['schedule-agent'] = ['CLIENT'] if e.organizer.respond_to?(:ical_params)
        e.attendee.each do |a|
          a.ical_params['schedule-agent'] = ['CLIENT']
          next if adresa(a) != ja

          a.ical_params['partstat'] = ['ACCEPTED']
          a.ical_params.delete('rsvp')
        end
      end

      jen_vyjimky = kopie.events.all? { |e| e.recurrence_id.present? }
      if jen_vyjimky && existujici
        # zmena jednoho vyskytu rady, ktera uz v kalendari je: vlozit / nahradit vyskyt v ulozene rade
        ulozeny = Icalendar::Calendar.parse(dav('GET', existujici, login, heslo).body.to_s.force_encoding('UTF-8')).first
        kopie.events.each do |nova|
          ulozeny.events.reject! { |e| e.recurrence_id.present? && e.recurrence_id.to_s == nova.recurrence_id.to_s }
          ulozeny.add_event(nova)
        end
        kopie.timezones.each { |tz| ulozeny.add_timezone(tz) if ulozeny.timezones.none? { |t| t.tzid.to_s == tz.tzid.to_s } }
        kopie = ulozeny
      elsif jen_vyjimky
        # rada v kalendari neni: ulozit vyskyt jako samostatnou schuzku
        kopie.events.each { |e| e.recurrence_id = nil }
      end

      cesta = existujici || "#{kal.chomp('/')}/#{uid.gsub(%r{[^A-Za-z0-9._-]}, '_')[0, 120]}.ics"
      odp = dav('PUT', cesta, login, heslo, kopie.to_ical, 'Content-Type' => 'text/calendar; charset=utf-8')
      raise Chyba, "#{__('Saving to the calendar failed.')} (#{odp.code})" if odp.code.to_i >= 300
    end

    # Cela schuzka -> smazat. Jen jeden vyskyt rady -> v ulozene rade ho vynechat (EXDATE), zbytek
    # rady zustane.
    def odebrat_z_kalendare(cal, existujici, login, heslo)
      vyskyty = cal.events.select { |e| e.recurrence_id.present? }
      if vyskyty.empty? || vyskyty.size != cal.events.size
        dav('DELETE', existujici, login, heslo)
        return
      end

      ulozeny = Icalendar::Calendar.parse(dav('GET', existujici, login, heslo).body.to_s.force_encoding('UTF-8')).first
      rada = ulozeny.events.find { |e| e.recurrence_id.blank? }
      if !rada
        dav('DELETE', existujici, login, heslo)
        return
      end

      vyskyty.each do |v|
        ulozeny.events.reject! { |e| e.recurrence_id.present? && e.recurrence_id.to_s == v.recurrence_id.to_s }
        rada.append_exdate(v.recurrence_id)
      end
      dav('PUT', existujici, login, heslo, ulozeny.to_ical, 'Content-Type' => 'text/calendar; charset=utf-8')
    end

    def poslat_odpoved(cal, ev, user, clanek, ja, akce, poznamka, navrh_od, navrh_do)
      navrh = akce == 'odmitnout_navrh' && navrh_od.present? && navrh_do.present?
      stav = akce == 'prijmout_odpoved' ? 'ACCEPTED' : 'DECLINED'
      odpoved = Icalendar::Calendar.new
      odpoved.prodid = '-//Svitim pro tebe//Zammad pozvanky//CS'
      odpoved.ip_method = navrh ? 'COUNTER' : 'REPLY'
      cal.timezones.each { |tz| odpoved.add_timezone(tz) } if !navrh
      odpoved.event do |e|
        e.uid = ev.uid
        e.sequence = ev.sequence if ev.sequence
        e.dtstamp = Icalendar::Values::DateTime.new(Time.now.utc, 'tzid' => 'UTC')
        e.summary = ev.summary
        e.recurrence_id = ev.recurrence_id if ev.recurrence_id.present?
        if navrh
          e.dtstart = Icalendar::Values::DateTime.new(Time.zone.parse(navrh_od).utc, 'tzid' => 'UTC')
          e.dtend = Icalendar::Values::DateTime.new(Time.zone.parse(navrh_do).utc, 'tzid' => 'UTC')
        else
          e.dtstart = ev.dtstart
          e.dtend = ev.dtend if ev.dtend
        end
        e.organizer = ev.organizer
        e.append_attendee Icalendar::Values::CalAddress.new("mailto:#{ja}", 'partstat' => stav, 'cn' => user.fullname)
        e.comment = poznamka if poznamka.present?
      end

      predpona = { 'prijmout_odpoved' => 'Přijato', 'odmitnout' => 'Odmítnuto', 'odmitnout_navrh' => 'Navržen nový čas' }[akce]
      cas = ->(t) { t.in_time_zone('Europe/Prague').strftime('%-d. %-m. %Y %H:%M') }
      radky = ["#{user.fullname} – #{predpona.downcase}: #{text(ev.summary)}"]
      radky << "Navrhovaný nový čas: #{cas.call(Time.zone.parse(navrh_od))} – #{cas.call(Time.zone.parse(navrh_do))}" if navrh
      radky << poznamka.to_s if poznamka.present?
      telo = radky.map { |r| "<p>#{CGI.escapeHTML(r)}</p>" }.join

      ticket = clanek.ticket
      ::Ticket::Article.transaction do
        a = ::Ticket::Article.create!(
          ticket_id:    ticket.id,
          type_id:      ::Ticket::Article::Type.lookup(name: 'email').id,
          sender_id:    ::Ticket::Article::Sender.lookup(name: 'Agent').id,
          to:           adresa(ev.organizer),
          subject:      "#{predpona}: #{text(ev.summary)}",
          body:         telo,
          content_type: 'text/html',
          internal:     false,
          in_reply_to:  clanek.message_id,
          created_by_id: user.id,
          updated_by_id: user.id,
        )
        Store.create!(
          object:        'Ticket::Article',
          o_id:          a.id,
          data:          odpoved.to_ical,
          filename:      navrh ? 'counter.ics' : 'reply.ics',
          preferences:   { 'Content-Type' => "text/calendar; charset=UTF-8; method=#{odpoved.ip_method}", 'svitim_imip' => odpoved.ip_method },
          created_by_id: user.id,
        )
      end
    end
  end
end
