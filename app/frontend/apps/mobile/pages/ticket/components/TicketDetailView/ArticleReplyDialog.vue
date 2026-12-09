<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { cloneDeep, isEqual } from 'lodash-es'
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'

import type { FormRef } from '#shared/components/Form/types.ts'
import { useConfirmation } from '#shared/composables/useConfirmation.ts'
import { useSvitimCitace } from '#shared/svitim/useSvitimCitace.ts'
import type { TicketById } from '#shared/entities/ticket/types.ts'

import CommonButton from '#mobile/components/CommonButton/CommonButton.vue'
import CommonDialog from '#mobile/components/CommonDialog/CommonDialog.vue'
import { closeDialog } from '#mobile/composables/useDialog.ts'

import type { FormKitNode } from '@formkit/core'
import type { ShallowRef } from 'vue'

interface Props {
  name: string
  ticket: TicketById
  articleFormGroupNode?: FormKitNode
  newTicketArticlePresent: boolean
  needSpaceForSaveBanner: boolean
  form: ShallowRef<FormRef | undefined>
}

const props = defineProps<Props>()

const emit = defineEmits<{
  'show-article-form': []
  'hide-article-form': []
  discard: []
  done: []
  send: []
}>()

const label = computed(() => (props.newTicketArticlePresent ? __('Edit reply') : __('Add reply')))
const firstChangeDetected = ref(false)

const articleFormGroupNodeContext = computed(() => props.articleFormGroupNode?.context)

const rememberArticleFormData = cloneDeep({
  ...articleFormGroupNodeContext.value?._value,
  __init: true,
})

// A fresh reply is dirty from the start, because opening it applies programmatic values. The form
// marks that opening phase with formNode.context._open (set while opening, cleared once it has
// settled), so we ignore any commit during it and flag the reply as edited on the first change a
// user makes afterwards — to any field in the article group.
// Svitim (8. 12. 2026): skupina „article“ muze vzniknout az po otevreni okna -- naslouchat,
//   jakmile se objevi (driv se posluchac nepripojil a „Hotovo“ zustalo zesvetlene).
if (!props.newTicketArticlePresent) {
  watch(
    () => props.articleFormGroupNode,
    (groupNode, _old, onCleanup) => {
      if (!groupNode || firstChangeDetected.value) return
      const receipt = groupNode.on('commit', () => {
        if (groupNode.root.context?._open) return
        firstChangeDetected.value = true
        groupNode.off(receipt)
      })
      onCleanup(() => groupNode.off(receipt))
    },
    { immediate: true },
  )
}

const dialogFormIsDirty = computed(() => {
  if (!props.newTicketArticlePresent) return firstChangeDetected.value

  return !isEqual(rememberArticleFormData, articleFormGroupNodeContext.value?._value)
})

const { waitForConfirmation } = useConfirmation()

const cancelDialog = async () => {
  if (dialogFormIsDirty.value) {
    const confirmed = await waitForConfirmation(
      __('Are you sure? You have changes that will get lost.'),
      {
        buttonLabel: __('Discard changes'),
        buttonVariant: 'danger',
      },
    )

    if (!confirmed) return
  }

  // Set article form data back to the remembered state.
  // For the first time we need to do nothing, because the article
  // group will be removed again from the form.
  if (props.newTicketArticlePresent) {
    props.articleFormGroupNode?.input(rememberArticleFormData)
  }

  closeDialog(props.name)
}

const discardDialog = async () => {
  const confirmed = await waitForConfirmation(
    __('Are you sure? The prepared article will be removed.'),
    {
      buttonLabel: __('Discard article'),
      buttonVariant: 'danger',
    },
  )

  if (!confirmed) return

  // Reset only the article group.
  props.articleFormGroupNode?.reset()

  emit('discard')
  closeDialog(props.name)
}

// Svitim (8. 12. 2026): po ťuknutí do textu a vyjetí klávesnice drzet kurzor na viditelnem
//   miste (nahore), ne skakat na konec odpovedi/ticketu.
const svitimUkazKurzor = () => {
  const editor = document.activeElement as HTMLElement | null
  if (!editor?.classList.contains('ProseMirror') || !editor.closest('[role=dialog]')) return
  const sel = window.getSelection()
  if (!sel?.rangeCount) return
  let kurzor = sel.getRangeAt(0).getBoundingClientRect()
  if (!kurzor.height) {
    const uzel = sel.anchorNode instanceof Element ? sel.anchorNode : sel.anchorNode?.parentElement
    if (!uzel) return
    kurzor = uzel.getBoundingClientRect()
  }
  let kontejner: HTMLElement | null = editor.parentElement
  while (kontejner) {
    const oy = getComputedStyle(kontejner).overflowY
    if ((oy === 'auto' || oy === 'scroll') && kontejner.scrollHeight > kontejner.clientHeight)
      break
    kontejner = kontejner.parentElement
  }
  if (!kontejner) return
  const box = kontejner.getBoundingClientRect()
  const vv = window.visualViewport
  const spodek = Math.min(box.bottom, vv ? vv.offsetTop + vv.height : window.innerHeight) - 24
  const vrsek = Math.max(box.top, vv ? vv.offsetTop : 0) + 8
  if (kurzor.bottom > spodek || kurzor.top < vrsek)
    kontejner.scrollTop += kurzor.top - (vrsek + 72)
}
let svitimCasovac: ReturnType<typeof setTimeout> | undefined
const svitimPoFokusu = (event: FocusEvent) => {
  if (!(event.target as HTMLElement | null)?.classList?.contains('ProseMirror')) return
  clearTimeout(svitimCasovac)
  svitimCasovac = setTimeout(svitimUkazKurzor, 350)
}

onMounted(() => {
  emit('show-article-form')
  document.addEventListener('focusin', svitimPoFokusu)
  window.visualViewport?.addEventListener('resize', svitimUkazKurzor)
})

onUnmounted(() => {
  emit('hide-article-form')
  document.removeEventListener('focusin', svitimPoFokusu)
  window.visualViewport?.removeEventListener('resize', svitimUkazKurzor)
  clearTimeout(svitimCasovac)
})

// Svitim (9. 12. 2026): sbalena citace jako na PC
const svitimKoren = ref<HTMLElement>()
const { stavCitace, prepniPriKliku } = useSvitimCitace(svitimKoren)

const close = () => {
  emit('done')
  closeDialog(props.name)
}

</script>

<template>
  <CommonDialog class="w-full" :name="name" :label="label">
    <template #before-label>
      <CommonButton transparent-background @click="cancelDialog">
        {{ $t('Cancel') }}
      </CommonButton>
    </template>
    <template #after-label>
      <!-- Svitim (30. 11. 2026): odesila zlute „Odeslat“ vpravo dole (spodni lista); tady jen
           „Hotovo“ = zavrit a nechat odpoved rozepsanou. -->
      <CommonButton
        variant="primary"
        :disabled="!dialogFormIsDirty"
        transparent-background
        @pointerdown.stop
        @click="close()"
        @keypress.space.prevent="close()"
      >
        {{ $t('Done') }}
      </CommonButton>
    </template>
    <div
      ref="svitimKoren"
      class="w-full p-4"
      :data-svitim-citace="stavCitace"
      @click.capture="prepniPriKliku"
    >
      <div data-ticket-article-reply-form />
      <FormKit
        v-if="newTicketArticlePresent"
        variant="danger"
        wrapper-class="mt-4 flex grow justify-center items-center"
        input-class="py-2 px-4 w-full h-14 rounded-xl select-none"
        name="discardArticle"
        type="button"
        @click="discardDialog"
      >
        {{ $t('Discard your unsaved changes') }}
      </FormKit>
      <div class="transition-all" :class="{ 'pb-16': needSpaceForSaveBanner }"></div>
    </div>
  </CommonDialog>
</template>
