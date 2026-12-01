// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// Svitim pro tebe (fork, Filip 1. 12. 2026): uzavreny, smazany nebo spamovy ticket zmizi ze
// zalozek. Hlida se ZMENA stavu (otevreny -> uzavreny / nedostupny), takze uzavreny ticket
// otevreny treba z hledani v zalozkach normalne zustane. Aktivni zalozku tu nezavirame --
// tu resi „Zavřít záložku při uzavření tiketu“ (navrat na prehled) a tlacitka Spam / Koš.
import { watch } from 'vue'

import {
  EnumTaskbarEntity,
  EnumTaskbarEntityAccess,
  EnumTicketStateColorCode,
} from '#shared/graphql/types.ts'

import { useUserCurrentTaskbarTabsStore } from '#desktop/entities/user/current/stores/taskbarTabs.ts'

type Stav = 'otevreny' | 'pryc'

/** Zavre zalozku ticketu (GraphQL ID), pokud je otevrena a neni prave aktivni. */
export const svitimZavritZalozkuTicketu = (ticketId: string, i_aktivni = false) => {
  const store = useUserCurrentTaskbarTabsStore()
  const zalozka = store.taskbarTabList.find(
    (tab) => (tab.entity as { id?: string } | undefined)?.id === ticketId,
  )
  if (!zalozka?.taskbarTabId) return
  if (!i_aktivni && zalozka.tabEntityKey === store.activeTaskbarTabEntityKey) return
  store.deleteTaskbarTab(zalozka.taskbarTabId, true)
}

export const useSvitimZalozky = () => {
  const store = useUserCurrentTaskbarTabsStore()
  const predtim = new Map<string, Stav>()

  watch(
    () =>
      store.taskbarTabList.map((tab) => ({
        id: tab.taskbarTabId,
        klic: tab.tabEntityKey,
        barva: (tab.entity as { stateColorCode?: string } | undefined)?.stateColorCode,
        pristup: tab.entityAccess,
        ticket: tab.type === EnumTaskbarEntity.TicketZoom,
      })),
    (zalozky) => {
      zalozky.forEach(({ id, klic, barva, pristup, ticket }) => {
        if (!id || !ticket) return
        const nyni: Stav =
          (pristup && pristup !== EnumTaskbarEntityAccess.Granted) ||
          barva === EnumTicketStateColorCode.Closed
            ? 'pryc'
            : 'otevreny'
        const pred = predtim.get(klic)
        predtim.set(klic, nyni)
        if (pred !== 'otevreny' || nyni !== 'pryc') return
        if (klic === store.activeTaskbarTabEntityKey) return
        store.deleteTaskbarTab(id, true)
      })
    },
  )
}
