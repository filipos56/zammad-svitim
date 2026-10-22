// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// Svitim pro tebe (fork, 22. 10. 2026): odpovidani v mobilu stejne jako na pocitaci.
// Spodni tlacitko „Odpověď“ neotevira interni poznamku, ale odpoved zakaznikovi:
// u chatu do chatu, jinak na posledni zpravu zakaznika (e-mail / SMS).
// Odpoved na posledni zpravu zakaznika sem zapisuje seznam zprav (ArticlesList).

import { shallowRef } from 'vue'

export interface SvitimPrimaryReply {
  label: string
  run: () => unknown
}

export const svitimLastCustomerReply = shallowRef<() => SvitimPrimaryReply | undefined>()
