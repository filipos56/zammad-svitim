<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, 30. 11. 2026): na konci radku v prehledu ikony Spam a Smazat (Filip).
     Spam = uzavrit se stitkem "spam" + zablokovat odesilatele (domenu, u verejnych schranek adresu).
     Smazat = do kose (slozka „Smazané“, 30 dni), vsichni operatori (Filip 10. 12.); ve slozce Smazané „Obnovit“. Bez potvrzovani: radek hned zmizi, 6 s jde akci vratit (svitimRowActions.ts). -->
<script setup lang="ts">
import { computed } from 'vue'
import { useRoute } from 'vue-router'

import { useSessionStore } from '#shared/stores/session.ts'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'

import { svitimObnovitTicket, svitimRowAction, svitimZavritTicket } from './svitimRowActions.ts'

const props = defineProps<{
  ticket: { id: string; title?: string | null }
}>()

const session = useSessionStore()
const canDelete = session.hasPermission('ticket.agent')
const route = useRoute()
const veSmazanych = computed(() => route.params.overviewLink === 'smazane')
const restore = () => svitimObnovitTicket(props.ticket.id)

// ID ticketu se bere v okamziku kliknuti (radky prehledu se mohou preskladat).
const close = () => svitimZavritTicket(props.ticket.id)
const markSpam = () => svitimRowAction('spam', props.ticket.id)
const remove = () => svitimRowAction('delete', props.ticket.id)
</script>

<template>
  <div class="flex items-center justify-center gap-1" @click.stop @keydown.stop>
    <CommonButton
      v-if="veSmazanych"
      v-tooltip="$t('Restore')"
      :aria-label="$t('Restore')"
      icon="arrow-counterclockwise"
      size="small"
      variant="neutral"
      @click="restore"
    />
    <CommonButton
      v-if="!veSmazanych"
      v-tooltip="$t('Close ticket')"
      :aria-label="$t('Close ticket')"
      icon="check-circle-no"
      size="small"
      variant="neutral"
      @click="close"
    />
    <CommonButton
      v-if="!veSmazanych"
      v-tooltip="$t('Mark as spam')"
      :aria-label="$t('Mark as spam')"
      icon="exclamation-triangle"
      size="small"
      variant="neutral"
      @click="markSpam"
    />
    <CommonButton
      v-if="canDelete && !veSmazanych"
      v-tooltip="$t('Delete ticket')"
      :aria-label="$t('Delete ticket')"
      icon="trash3"
      size="small"
      variant="neutral"
      @click="remove"
    />
  </div>
</template>
