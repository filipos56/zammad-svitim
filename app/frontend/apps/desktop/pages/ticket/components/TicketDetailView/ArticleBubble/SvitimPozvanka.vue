<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, Filip 3. 12. 2026): panel pozvanky na schuzku (priloha .ics) v bubline
     zpravy -- prijmout / odmitnout / navrhnout novy cas jako v Outlooku. Ulozi do Nextcloud kalendare
     operatora a organizatorovi posle odpoved (lib/svitim/pozvanky.rb). -->
<script setup lang="ts">
import gql from 'graphql-tag'
import { computed, onMounted, ref } from 'vue'

import { NotificationTypes, useNotifications } from '#shared/components/CommonNotifications/index.ts'
import { getApolloClient } from '#shared/server/apollo/client.ts'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'

const props = defineProps<{ storeId: number }>()

interface Pozvanka {
  metoda: string
  nazev: string
  od?: string
  do?: string
  celyDen: boolean
  misto?: string
  organizator?: string
  organizatorEmail?: string
  opakovana: boolean
  mojeAdresa?: string
  nastaveno: boolean
}

const INFO = gql`
  query ticketSvitimInvitation($storeInternalId: Int!) {
    ticketSvitimInvitation(storeInternalId: $storeInternalId)
  }
`
const ODPOVED = gql`
  mutation ticketSvitimInvitationRespond(
    $storeInternalId: Int!
    $akce: String!
    $poznamka: String
    $navrhOd: String
    $navrhDo: String
  ) {
    ticketSvitimInvitationRespond(
      storeInternalId: $storeInternalId
      akce: $akce
      poznamka: $poznamka
      navrhOd: $navrhOd
      navrhDo: $navrhDo
    ) {
      success
      zprava
    }
  }
`
const PRISTUP = gql`
  mutation ticketSvitimNextcloudAccess($login: String!, $heslo: String!) {
    ticketSvitimNextcloudAccess(login: $login, heslo: $heslo) {
      success
      zprava
    }
  }
`

const { notify } = useNotifications()

const pozvanka = ref<Pozvanka | null>(null)
const akce = ref('prijmout_bez') // Filip 3. 12.: vychozi = prijmout bez odpovedi
const poznamka = ref('')
const navrhOd = ref('')
const navrhDo = ref('')
const pracuji = ref(false)
const hotovo = ref('')
const login = ref('')
const heslo = ref('')

const zrusena = computed(() => pozvanka.value?.metoda === 'CANCEL')

const MOZNOSTI = [
  { hodnota: 'prijmout_odpoved', text: 'Přijmout a poslat odpověď organizátorovi' },
  { hodnota: 'prijmout_bez', text: 'Přijmout a neposílat odpověď organizátorovi' },
  { hodnota: 'odmitnout', text: 'Odmítnout' },
  { hodnota: 'odmitnout_navrh', text: 'Odmítnout a navrhnout nový čas' },
]

const naLokalni = (iso?: string) => {
  if (!iso) return ''
  const d = new Date(iso)
  const p = (n: number) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}`
}

const kdy = computed(() => {
  const z = pozvanka.value
  if (!z?.od) return ''
  const od = new Date(z.od)
  const den = od.toLocaleDateString('cs-CZ', { weekday: 'short', day: 'numeric', month: 'numeric', year: 'numeric' })
  if (z.celyDen) return `${den}, celý den`
  const cas = (d: Date) => d.toLocaleTimeString('cs-CZ', { hour: '2-digit', minute: '2-digit' })
  return `${den} ${cas(od)}${z.do ? `–${cas(new Date(z.do))}` : ''}`
})

const nacist = async () => {
  try {
    const vysledek = await getApolloClient().query({
      query: INFO,
      variables: { storeInternalId: props.storeId },
      fetchPolicy: 'no-cache',
    })
    pozvanka.value = (vysledek.data?.ticketSvitimInvitation as Pozvanka) || null
    if (pozvanka.value) {
      navrhOd.value = naLokalni(pozvanka.value.od)
      navrhDo.value = naLokalni(pozvanka.value.do)
      if (zrusena.value) akce.value = 'odstranit'
    }
  } catch {
    pozvanka.value = null
  }
}

onMounted(nacist)

const ulozitPristup = async () => {
  pracuji.value = true
  try {
    const v = await getApolloClient().mutate({
      mutation: PRISTUP,
      variables: { login: login.value, heslo: heslo.value },
    })
    const r = v.data?.ticketSvitimNextcloudAccess
    if (!r?.success) throw new Error(r?.zprava || 'Chyba')
    heslo.value = ''
    notify({ id: 'svitim-pozvanka', type: NotificationTypes.Success, message: 'Přístup ke kalendáři uložen.' })
    await nacist()
  } catch (e) {
    notify({ id: 'svitim-pozvanka', type: NotificationTypes.Error, message: (e as Error).message })
  } finally {
    pracuji.value = false
  }
}

const provest = async () => {
  pracuji.value = true
  try {
    const navrh = akce.value === 'odmitnout_navrh'
    const v = await getApolloClient().mutate({
      mutation: ODPOVED,
      variables: {
        storeInternalId: props.storeId,
        akce: akce.value,
        poznamka: poznamka.value || null,
        navrhOd: navrh && navrhOd.value ? new Date(navrhOd.value).toISOString() : null,
        navrhDo: navrh && navrhDo.value ? new Date(navrhDo.value).toISOString() : null,
      },
    })
    const r = v.data?.ticketSvitimInvitationRespond
    if (!r?.success) throw new Error(r?.zprava || 'Chyba')
    hotovo.value = {
      prijmout_odpoved: 'Přijato – v kalendáři, odpověď odeslána organizátorovi.',
      prijmout_bez: 'Přijato – uloženo do kalendáře (bez odpovědi).',
      odmitnout: 'Odmítnuto – odpověď odeslána organizátorovi.',
      odmitnout_navrh: 'Odmítnuto – organizátor dostal návrh nového času.',
      odstranit: 'Odstraněno z kalendáře.',
    }[akce.value] as string
    notify({ id: 'svitim-pozvanka', type: NotificationTypes.Success, message: hotovo.value })
  } catch (e) {
    notify({ id: 'svitim-pozvanka', type: NotificationTypes.Error, message: (e as Error).message })
  } finally {
    pracuji.value = false
  }
}
</script>

<template>
  <div
    v-if="pozvanka"
    class="svitim-pozvanka mb-2 flex flex-col gap-2 rounded-lg border border-blue-700/40 bg-blue-50 p-3 text-sm text-black dark:bg-gray-600 dark:text-white"
    data-test-id="svitim-pozvanka"
    @click.stop
  >
    <div class="flex flex-wrap items-baseline gap-x-2">
      <span class="font-semibold">📅 {{ zrusena ? 'Zrušená schůzka' : 'Pozvánka' }}: {{ pozvanka.nazev }}</span>
      <span class="text-gray-100 dark:text-neutral-400">{{ kdy }}</span>
    </div>
    <div class="text-xs text-gray-100 dark:text-neutral-400">
      <span v-if="pozvanka.organizator">Organizátor: {{ pozvanka.organizator }}</span>
      <span v-if="pozvanka.misto"> · {{ pozvanka.misto }}</span>
      <span v-if="pozvanka.opakovana"> · opakovaná schůzka</span>
    </div>

    <div v-if="hotovo" class="font-semibold text-green-500">✓ {{ hotovo }}</div>

    <template v-else-if="!pozvanka.nastaveno">
      <div class="text-xs">
        Pro uložení do kalendáře zadej jednou svůj přístup do Nextcloudu: login a
        <b>heslo aplikace</b> (Nextcloud → Nastavení → Zabezpečení → Vytvořit nové heslo aplikace).
        Heslo se uloží zašifrovaně a použije se jen pro tvůj kalendář.
      </div>
      <div class="flex flex-wrap items-center gap-2">
        <input
          v-model="login"
          class="rounded border border-neutral-300 bg-white px-2 py-1 text-black dark:bg-gray-500 dark:text-white"
          placeholder="Nextcloud login"
          autocomplete="off"
        />
        <input
          v-model="heslo"
          type="password"
          class="rounded border border-neutral-300 bg-white px-2 py-1 text-black dark:bg-gray-500 dark:text-white"
          placeholder="Heslo aplikace"
          autocomplete="new-password"
        />
        <CommonButton variant="primary" size="medium" :disabled="pracuji || !login || !heslo" @click="ulozitPristup">
          Uložit přístup
        </CommonButton>
      </div>
    </template>

    <template v-else>
      <div class="flex flex-wrap items-center gap-2">
        <select
          v-model="akce"
          class="rounded border border-neutral-300 bg-white px-2 py-1 text-black dark:bg-gray-500 dark:text-white"
          aria-label="Odpověď na pozvánku"
        >
          <option v-if="zrusena" value="odstranit">Odstranit z kalendáře</option>
          <template v-else>
            <option v-for="m in MOZNOSTI" :key="m.hodnota" :value="m.hodnota">{{ m.text }}</option>
          </template>
        </select>
        <CommonButton variant="primary" size="medium" :disabled="pracuji" @click="provest">Provést</CommonButton>
      </div>
      <div v-if="akce === 'odmitnout_navrh'" class="flex flex-wrap items-center gap-2 text-xs">
        Nový čas od
        <input v-model="navrhOd" type="datetime-local" class="rounded border border-neutral-300 bg-white px-2 py-1 text-black dark:bg-gray-500 dark:text-white" />
        do
        <input v-model="navrhDo" type="datetime-local" class="rounded border border-neutral-300 bg-white px-2 py-1 text-black dark:bg-gray-500 dark:text-white" />
      </div>
      <input
        v-if="['prijmout_odpoved', 'odmitnout', 'odmitnout_navrh'].includes(akce)"
        v-model="poznamka"
        class="rounded border border-neutral-300 bg-white px-2 py-1 text-black dark:bg-gray-500 dark:text-white"
        placeholder="Poznámka pro organizátora (nepovinné)"
      />
    </template>
  </div>
</template>
