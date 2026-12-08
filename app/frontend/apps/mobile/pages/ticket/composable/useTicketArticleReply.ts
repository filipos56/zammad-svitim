// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

import { computed, ref, watch } from 'vue'
import { useRoute } from 'vue-router'

import type { FormRef } from '#shared/components/Form/types.ts'
import type { TicketById } from '#shared/entities/ticket/types.ts'

import { useDialog } from '#mobile/composables/useDialog.ts'

import type { Ref, ShallowRef } from 'vue'

interface ReplyDialogOptions {
  updateFormLocation: (location: string) => void
  // Svitim pro tebe (fork): tlacitko „Odeslat“ v okne odpovedi.
  onSend?: () => void
}

export const useTicketArticleReply = (
  ticket: Ref<TicketById | undefined>,
  form: ShallowRef<FormRef | undefined>,
  needSpaceForSaveBanner: Ref<boolean>,
) => {
  const newTicketArticleRequested = ref(false)
  const newTicketArticlePresent = ref(false)

  // Svitim pro tebe (fork, 8. 12. 2026): skupina „article“ ve formulari vznika az po otevreni
  //   okna odpovedi; getNodeByName neni reaktivni, takze computed zustal na undefined a
  //   „Odeslat“ i „Hotovo“ byly porad zesvetlene. Pri kazdem novem poli ve formulari prepocitat.
  const svitimNovePole = ref(0)
  watch(
    () => form.value?.formNode,
    (formNode, _old, onCleanup) => {
      if (!formNode) return
      const receipt = formNode.on('child', () => {
        svitimNovePole.value += 1
      })
      onCleanup(() => formNode.off(receipt))
    },
    { immediate: true },
  )

  const articleFormGroupNode = computed(() => {
    // oxlint-disable-next-line no-unused-expressions
    svitimNovePole.value
    if (!newTicketArticlePresent.value && !newTicketArticleRequested.value) return undefined

    return form.value?.getNodeByName('article')
  })

  const isArticleFormGroupValid = computed(() => {
    return !!articleFormGroupNode.value?.context?.state.valid
  })

  const articleReplyDialog = useDialog({
    name: 'ticket-article-reply',
    component: () =>
      import('#mobile/pages/ticket/components/TicketDetailView/ArticleReplyDialog.vue'),
    beforeOpen: () => {
      newTicketArticleRequested.value = true
    },
    afterClose: () => {
      newTicketArticleRequested.value = false
    },
  })

  const rememberArticleFormGroup = () => {
    newTicketArticlePresent.value = true
  }

  const route = useRoute()

  const resetDirtyTicketState = () => {
    const stateId = form.value?.getNodeByName('state_id')
    const isDefaultFollowUpStateSet = form.value?.getNodeByName('isDefaultFollowUpStateSet')

    if (!stateId || !isDefaultFollowUpStateSet || !isDefaultFollowUpStateSet.value) return false

    // If the default follow-up state was set, then we want to reset the state on article discard.
    //   See `app/models/form_updater/updater/ticket/edit.rb` for more info.
    stateId.reset()
    isDefaultFollowUpStateSet.reset()

    return true
  }

  const openArticleReplyDialog = async ({ updateFormLocation, onSend }: ReplyDialogOptions) => {
    if (!ticket.value) return

    return articleReplyDialog.open({
      name: articleReplyDialog.name,
      ticket,
      form,
      needSpaceForSaveBanner,
      newTicketArticlePresent,
      articleFormGroupNode,
      updateFormLocation,
      onDone() {
        rememberArticleFormGroup()
      },
      onSend() {
        onSend?.()
      },
      onDiscard() {
        newTicketArticlePresent.value = false

        resetDirtyTicketState()
      },
      onShowArticleForm() {
        updateFormLocation('[data-ticket-article-reply-form]')
      },
      onHideArticleForm() {
        if (route.name === 'TicketInformationDetails') {
          updateFormLocation('[data-ticket-edit-form]')
          return
        }

        updateFormLocation('body')
      },
    })
  }

  const closeArticleReplyDialog = (rememberArticle = false) => {
    if (rememberArticle) rememberArticleFormGroup()

    return articleReplyDialog.close()
  }

  return {
    articleReplyDialog,
    newTicketArticleRequested,
    newTicketArticlePresent,
    articleFormGroupNode,
    isArticleFormGroupValid,
    openArticleReplyDialog,
    closeArticleReplyDialog,
  }
}
