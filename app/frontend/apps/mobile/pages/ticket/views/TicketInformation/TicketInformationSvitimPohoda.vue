<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
// Svitim pro tebe (fork, 22. 10. 2026): zalozka „Objednávky (Pohoda)“ v mobilu -- stejny obsah
// jako panel na pocitaci (desktop SvitimPohoda.vue): vsechny objednavky zakaznika, nejnovejsi
// nahore, stav, uhrazeno / doruceno, zbozi na rozkliknuti, reklamace.
import gql from 'graphql-tag'
import { computed, ref, watch } from 'vue'

import { getApolloClient } from '#shared/server/apollo/client.ts'

import { useTicketInformation } from '../../composable/useTicketInformation.ts'

interface Polozka {
  nazev: string
  mnozstvi: number
  mj: string
}
interface Objednavka {
  cislo: string
  datum: string
  kc: number | null
  stav: string
  dopravce: string
  uhrazeno: boolean
  uhrazeno_dne: string
  doruceno: boolean
  storno: boolean
  zbozi: Polozka[]
}
interface Reklamace {
  cislo: string
  datum: string
  zbozi: string
  stav: string
}
interface PohodaData {
  data_k: string
  telefon: string | null
  objednavky: Objednavka[]
  reklamace: Reklamace[]
}

const QUERY = gql`
  query ticketSvitimPohoda($ticketId: ID!) {
    ticketSvitimPohoda(ticketId: $ticketId)
  }
`

const { ticket } = useTicketInformation()
const ticketId = computed(() => ticket.value?.id)
const data = ref<PohodaData | null>(null)
const nacteno = ref(false)
const otevrene = ref<Record<string, boolean>>({})

const nacti = async () => {
  if (!ticketId.value) return
  try {
    const result = await getApolloClient().query({
      query: QUERY,
      variables: { ticketId: ticketId.value },
      fetchPolicy: 'network-only',
    })
    data.value = (result.data?.ticketSvitimPohoda as PohodaData) || null
  } catch {
    data.value = null
  }
  nacteno.value = true
}

watch(ticketId, nacti, { immediate: true })

const datum = (iso: string) => {
  if (!iso) return ''
  const [r, m, d] = iso.split('-')
  return `${Number(d)}. ${Number(m)}. ${r}`
}
const kc = (castka: number | null) =>
  castka === null ? '' : `${Math.round(castka).toLocaleString('cs-CZ')} Kč`

const objednavky = computed(() => data.value?.objednavky || [])
</script>

<template>
  <div class="flex flex-col gap-3 text-base" data-test-id="svitim-pohoda">
        <div v-if="!nacteno">Načítám…</div>

        <template v-else-if="!data">
          <div>
            Údaje z Pohody zatím nejsou (doplní se do minuty od nového ticketu).
          </div>
        </template>

        <template v-else>
          <div class="text-xs text-white/60">
            Pohoda k {{ data.data_k }} · kopie, ne živý stav
            <template v-if="data.telefon"> · tel. {{ data.telefon }}</template>
          </div>

          <div v-if="!objednavky.length">
            V Pohodě žádná objednávka na tento e-mail.
          </div>

          <div
            v-for="o in objednavky"
            :key="o.cislo"
            class="rounded-lg bg-gray-500 p-3"
            :class="{ 'opacity-60': o.storno }"
          >
            <div class="flex items-center justify-between gap-2">
              <span class="font-semibold text-white">{{ o.cislo }}</span>
              <span class="text-xs text-white/60">{{ datum(o.datum) }}</span>
            </div>
            <div class="mt-1 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs">
              <span
                class="rounded px-1.5 py-0.5"
                :class="
                  o.storno
                    ? 'bg-red/20 text-red'
                    : o.stav === 'Dokončeno'
                      ? 'bg-green/20 text-green'
                      : 'bg-gray-400 text-white/80'
                "
                >{{ o.stav }}</span
              >
              <span class="flex items-center gap-1" :title="o.uhrazeno_dne ? `uhrazeno ${datum(o.uhrazeno_dne)}` : ''">
                <CommonIcon :name="o.uhrazeno ? 'check-box-yes' : 'check-box-no'" size="tiny" />
                Uhrazeno
              </span>
              <span class="flex items-center gap-1">
                <CommonIcon :name="o.doruceno ? 'check-box-yes' : 'check-box-no'" size="tiny" />
                Doručeno
              </span>
            </div>
            <div class="mt-1 text-xs text-white/60">
              {{ kc(o.kc) }}<template v-if="o.dopravce"> · {{ o.dopravce }}</template>
            </div>
            <button
              v-if="o.zbozi.length"
              type="button"
              class="mt-1.5 flex items-center gap-1 text-xs text-blue"
              @click="otevrene[o.cislo] = !otevrene[o.cislo]"
            >
              <CommonIcon :name="otevrene[o.cislo] ? 'chevron-up' : 'chevron-down'" size="tiny" />
              Zboží ({{ o.zbozi.length }})
            </button>
            <!-- Svitim (30. 11. 2026): kazda polozka na vlastnim radku oddelena carou, mnozstvi ve vlastnim sloupci. -->
            <ul v-if="otevrene[o.cislo]" class="mt-1.5 flex flex-col text-sm">
              <li
                v-for="(p, i) in o.zbozi"
                :key="i"
                class="flex gap-2 border-t border-white/10 py-1 first:border-t-0"
              >
                <span class="w-14 shrink-0 font-semibold whitespace-nowrap text-white">{{ p.mnozstvi }} {{ p.mj }}</span>
                <span>{{ p.nazev }}</span>
              </li>
            </ul>
          </div>

          <template v-if="data.reklamace?.length">
            <div class="mt-1 font-semibold">Reklamace v Pohodě</div>
            <div v-for="r in data.reklamace" :key="r.cislo" class="text-xs">
              {{ r.cislo }} · {{ datum(r.datum) }} · {{ r.zbozi }} · {{ r.stav }}
            </div>
          </template>
        </template>
      </div>
</template>
