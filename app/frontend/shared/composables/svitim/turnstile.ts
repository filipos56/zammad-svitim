// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// Svitim pro tebe (fork, 6. 11. 2026): Cloudflare Turnstile na prihlasovaci strance.
// Widget vyresi neviditelny test, ziskany token se posle s prihlasenim a server ho overi
// u Cloudflare (lib/svitim/turnstile.rb). Token jde pouzit jen jednou -- po kazdem pokusu
// se widget resetuje a vyresi znovu.

import { ref } from 'vue'

interface TurnstileApi {
  render: (element: HTMLElement, options: Record<string, unknown>) => string
  reset: (widgetId?: string) => void
  remove: (widgetId?: string) => void
}

declare global {
  interface Window {
    turnstile?: TurnstileApi
  }
}

const SCRIPT_URL = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit'

const token = ref('')
let widgetId: string | undefined
let scriptPromise: Promise<void> | undefined

const loadScript = () => {
  if (window.turnstile) return Promise.resolve()
  scriptPromise ||= new Promise<void>((resolve, reject) => {
    const script = document.createElement('script')
    script.src = SCRIPT_URL
    script.async = true
    script.onload = () => resolve()
    script.onerror = () => {
      scriptPromise = undefined
      reject(new Error('Turnstile script failed to load'))
    }
    document.head.appendChild(script)
  })
  return scriptPromise
}

export const renderSvitimTurnstile = async (element: HTMLElement, siteKey: string) => {
  await loadScript()
  if (!window.turnstile) return
  if (widgetId !== undefined) window.turnstile.remove(widgetId)
  token.value = ''
  widgetId = window.turnstile.render(element, {
    sitekey: siteKey,
    language: 'cs',
    theme: 'auto',
    callback: (value: string) => {
      token.value = value
    },
    'expired-callback': () => {
      token.value = ''
    },
    'error-callback': () => {
      token.value = ''
    },
  })
}

export const removeSvitimTurnstile = () => {
  if (widgetId !== undefined) window.turnstile?.remove(widgetId)
  widgetId = undefined
  token.value = ''
}

export const svitimTurnstileActive = () => widgetId !== undefined

/** Pocka na token (widget obvykle potrebuje 1-2 s); po casovem limitu vrati, co ma. */
export const waitForSvitimTurnstileToken = async (timeout = 8000) => {
  const start = Date.now()
  while (!token.value && svitimTurnstileActive() && Date.now() - start < timeout) {
    // eslint-disable-next-line no-await-in-loop
    await new Promise((resolve) => setTimeout(resolve, 200))
  }
  return token.value
}

/** Po pokusu o prihlaseni: token uz je spotrebovany, vyresit novy. */
export const resetSvitimTurnstile = () => {
  token.value = ''
  if (widgetId !== undefined) window.turnstile?.reset(widgetId)
}
