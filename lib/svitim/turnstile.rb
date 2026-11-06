# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 6. 11. 2026): Cloudflare Turnstile pri prihlaseni (ochrana proti
# robotum, kteri zkouseji hesla). Overuje se na serveru, takze to nejde obejit jinou cestou.
# Klice: Setting svitim_turnstile_site_key (verejny, jde do prohlizece) a
# svitim_turnstile_secret (tajny, jen server). Bez tajneho klice je ochrana vypnuta.
# Kdyz je Cloudflare nedostupny, prihlaseni se pusti (zapise se varovani) -- radsi nez
# zamknout podporu venku.
module Svitim
  module Turnstile
    VERIFY_URL = 'https://challenges.cloudflare.com/turnstile/v0/siteverify'.freeze

    def self.enabled?
      Setting.get('svitim_turnstile_secret').present?
    end

    # Vraci nil, kdyz je vse v poradku, jinak chybovou hlasku pro uzivatele.
    def self.error_for(token, remote_ip = nil)
      return if !enabled?
      return __('Bot protection is not confirmed yet. Please wait a moment and try again.') if token.blank?

      uri = URI(VERIFY_URL)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 8) do |http|
        request = Net::HTTP::Post.new(uri)
        request.set_form_data({ secret: Setting.get('svitim_turnstile_secret'), response: token, remoteip: remote_ip }.compact)
        http.request(request)
      end
      result = JSON.parse(response.body)
      return if result['success']

      Rails.logger.info "Svitim::Turnstile: overeni odmitnuto #{result['error-codes'].inspect}"
      __('Bot protection failed. Please reload the page and try again.')
    rescue => e
      Rails.logger.warn "Svitim::Turnstile: Cloudflare nedostupny (#{e.class}: #{e.message}), prihlaseni povoleno"
      nil
    end

    # Skutecna IP navstevnika: pred Zammadem je Cloudflare -> Apache -> nginx.
    def self.remote_ip(request)
      request.headers['CF-Connecting-IP'].presence || request.remote_ip
    end
  end
end
