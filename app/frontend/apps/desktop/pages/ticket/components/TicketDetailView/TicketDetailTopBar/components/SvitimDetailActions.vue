<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, Filip 1. 12. 2026): Spam a Koš i v detailu ticketu (lista nahore vedle
     zvyrazneni). Stejne jako v prehledu: bez potvrzeni, 6 s jde akci vratit, ticket se zavre
     a zmizi ze zalozek, operator se vrati na prehled. -->
<script setup lang="ts">
import { computed, inject, type Ref } from 'vue'

import { useWalker } from '#shared/router/walker.ts'
import { useSessionStore } from '#shared/stores/session.ts'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'
import { svitimObnovitTicket, svitimRowAction } from '#desktop/components/svitim/svitimRowActions.ts'
import { svitimZavritZalozkuTicketu } from '#desktop/components/svitim/useSvitimZalozky.ts'

import { useTopBarHeader } from './useTopBarHeader.ts'

const { ticket } = useTopBarHeader()
const walker = useWalker()
const canDelete = useSessionStore().hasPermission('ticket.agent')
// Svitim (10. 12. 2026): ticket v kosi (stitek „smazáno“) -> misto kose „Obnovit“
const smazany = computed(() => (ticket.value?.tags || []).includes('smazáno'))
const obnovit = () => ticket.value?.id && svitimObnovitTicket(ticket.value.id)

// Uzavrit = stejna akce jako zlute tlacitko dole (vcetne brany stitku), viz TicketDetailViewContent.
const uzavreni = inject<{ uzavrit: () => Promise<void>; lze: Ref<boolean> } | undefined>(
  'svitimUzavrit',
  undefined,
)
const lzeUzavrit = computed(() => uzavreni?.lze.value ?? false)

const akce = (druh: 'spam' | 'delete') => {
  const id = ticket.value?.id
  if (!id) return
  svitimRowAction(druh, id)
  walker.back('/')
  svitimZavritZalozkuTicketu(id, true)
}
</script>

<template>
  <div class="flex items-center gap-1">
    <CommonButton
      v-if="uzavreni"
      v-tooltip="lzeUzavrit ? $t('Close ticket') : $t('Fill in the ticket labels first')"
      :aria-label="$t('Close ticket')"
      icon="check-circle-no"
      size="medium"
      variant="neutral"
      :disabled="!lzeUzavrit"
      @click="uzavreni.uzavrit()"
    />
    <CommonButton
      v-tooltip="$t('Mark as spam')"
      :aria-label="$t('Mark as spam')"
      icon="exclamation-triangle"
      size="medium"
      variant="neutral"
      @click="akce('spam')"
    />
    <CommonButton
      v-if="smazany"
      v-tooltip="$t('Restore')"
      :aria-label="$t('Restore')"
      icon="arrow-counterclockwise"
      size="medium"
      variant="neutral"
      @click="obnovit"
    />
    <CommonButton
      v-if="canDelete && !smazany"
      v-tooltip="$t('Delete ticket')"
      :aria-label="$t('Delete ticket')"
      icon="trash3"
      size="medium"
      variant="neutral"
      @click="akce('delete')"
    />
  </div>
</template>
