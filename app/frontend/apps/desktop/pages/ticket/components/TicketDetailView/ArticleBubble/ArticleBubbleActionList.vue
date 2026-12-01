<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { computed, ref } from 'vue'

import { useTicketArticleReplyAction } from '#shared/entities/ticket/composables/useTicketArticleReplyAction.ts'
import type { TicketArticle } from '#shared/entities/ticket/types.ts'
import { createArticleActions } from '#shared/entities/ticket-article/action/plugins/index.ts'
import { getArticleSelection } from '#shared/entities/ticket-article/composables/getArticleSelection.ts'
import { useApplicationStore } from '#shared/stores/application.ts'
import log from '#shared/utils/log.ts'

import CommonActionMenu from '#desktop/components/CommonActionMenu/CommonActionMenu.vue'
import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'
import type { MenuItem } from '#desktop/components/CommonPopoverMenu/types.ts'
import { useTicketInformation } from '#desktop/pages/ticket/composables/useTicketInformation.ts'

const props = defineProps<{
  position: 'left' | 'right'
  article: TicketArticle
}>()

const { ticket, isTicketEditable, showTicketArticleReplyForm, form } = useTicketInformation()

const buttonVariantBaseClasses =
  'border! border-neutral-100! outline-transparent! hover:border-blue-700! text-gray-100! dark:border-gray-900! dark:text-neutral-400!'

const buttonVariantClassExtension = computed(() => {
  if (props.position === 'left')
    return `${buttonVariantBaseClasses} hover:border-blue-800! bg-neutral-50! hover:dark:bg-gray-500! hover:bg-white! dark:bg-gray-500!`

  return `${buttonVariantBaseClasses} dark:hover:border-blue-700! bg-blue-100! dark:bg-stone-500!`
})

const { getNewArticleBody, openReplyForm } = useTicketArticleReplyAction(
  form,
  showTicketArticleReplyForm,
)

const disposeCallbacks: (() => unknown)[] = []

// Svitim (Filip 1. 12. 2026): „Stáhnout vše“ -- vsechny prilohy zpravy jako jeden ZIP. Jen kdyz
//   ma zprava aspon 2 prilohy; nenapadne tlacitko vedle hlavniho „Odpověď“.
const svitimPocetPriloh = computed(() => props.article.attachmentsWithoutInline?.length ?? 0)
const svitimStahnoutVse = () => {
  const api = useApplicationStore().config.api_path
  window.location.href = `${api}/svitim/ticket_articles/${props.article.internalId}/attachments_zip`
}

const onDispose = (callback: () => unknown) => {
  disposeCallbacks.push(callback)
}

const handleDisposeCallbacks = () => {
  disposeCallbacks.forEach((callback) => callback())
  disposeCallbacks.length = 0
}

const recalculateTriggerId = ref(0)

const articleSelection = (articleInternalId: number) => {
  try {
    // Can throw RangeError.
    return getArticleSelection(articleInternalId)
  } catch (err) {
    log.error('[Article Quote] Failed to parse article selection', err)
    return undefined
  }
}

const actions = computed(() => {
  // Recalculation trigger ID cannot be less than 0, so it's just a hint for Vue to recalculate this computed property.
  if (!ticket.value || recalculateTriggerId.value < 0) {
    return {
      popoverActions: [],
      alwaysVisibleActions: [],
    }
  }

  // Clear all side effects before recalculating actions.
  handleDisposeCallbacks()

  const articleActions = createArticleActions(ticket.value, props.article, 'desktop', {
    onDispose,
    recalculate: () => {
      recalculateTriggerId.value += 1
    },
  })

  const popoverActions: MenuItem[] = []
  const alwaysVisibleActions: MenuItem[] = []

  articleActions.forEach((action) => {
    const mappedAction = {
      key: action.name,
      label: action.label,
      icon: action.icon,
      link: action.link,
      ...(action.perform
        ? {
            onClick: () => {
              if (!ticket.value) return

              action.perform!(ticket.value, props.article, {
                formId: form.value?.formId ?? '',
                selection: articleSelection(props.article.internalId),
                openReplyForm,
                getNewArticleBody,
              })
            },
          }
        : {}),
    }

    if (action.alwaysVisible) {
      alwaysVisibleActions.push(mappedAction)
    } else {
      popoverActions.push(mappedAction)
    }
  })

  return {
    alwaysVisibleActions,
    popoverActions,
  }
})
// Svitim pro tebe (fork): akce, které jsou „hlavní odpověď“ zákazníkovi.
const SVITIM_HLAVNI_ODPOVED = ['email-reply', 'chat', 'sms']
</script>

<template>
  <div
    v-if="isTicketEditable"
    class="absolute bottom-0 flex w-fit translate-y-1/2 items-center gap-1 ltr:right-3 rtl:left-3 print:hidden"
    :class="{ 'ltr:left-3 rtl:right-3': position === 'left' }"
  >
    <div
      v-for="action in actions.alwaysVisibleActions"
      :key="action.key"
      data-test-id="top-level-article-action-container"
      class="order-1 flex items-center"
      :class="position === 'right' ? 'order-first' : 'order-last'"
    >
      <!-- Svitim pro tebe (fork): „Odpověď“ je nejpoužívanější tlačítko -> větší a výrazné
           (oranžová Oranžovky). Filip 19. 10. 2026. Ostatní akce beze změny. -->
      <CommonButton
        class="focus-visible:outline-offset-0! focus-visible:outline-blue-800!"
        :class="
          SVITIM_HLAVNI_ODPOVED.includes(action.key)
            ? 'bg-[#f59e0b]! px-3! py-1.5! text-sm! font-semibold text-black! hover:bg-[#d97706]!'
            : ['px-1 py-0.5! text-xs!', buttonVariantClassExtension]
        "
        :prefix-icon="action.icon"
        size="large"
        @click="action.onClick"
        >{{ $t(action.label) }}
      </CommonButton>
    </div>

    <div
      v-if="svitimPocetPriloh >= 2"
      class="order-1 flex items-center"
      :class="position === 'right' ? 'order-first' : 'order-last'"
    >
      <CommonButton
        class="px-1 py-0.5! text-xs! focus-visible:outline-offset-0! focus-visible:outline-blue-800!"
        :class="buttonVariantClassExtension"
        prefix-icon="download"
        size="large"
        @click="svitimStahnoutVse"
        >{{ $t('Download all (%s)', svitimPocetPriloh) }}
      </CommonButton>
    </div>

    <CommonActionMenu
      class="flex!"
      :entity="{ ticket, article }"
      button-size="medium"
      :placement="position === 'left' ? 'arrowStart' : 'arrowEnd'"
      :default-button-variant="position === 'left' ? 'neutral-dark' : 'neutral-light'"
      :actions="actions.popoverActions"
      no-single-action-mode
      z-index="20"
    />
  </div>
</template>
