<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import SvitimChatComposer from '#mobile/components/svitim/SvitimChatComposer.vue'

defineProps<{
  formInvalid: boolean
  newRepliesCount: number
  newArticlePresent: boolean
  canReply: boolean
  canSave: boolean
  canScrollDown: boolean
  hidden: boolean
  // Svitim pro tebe (fork, 22. 10. 2026): Odpověď od AI a Uzavřít ticket jako na pocitaci.
  canAiReply?: boolean
  canClose?: boolean
  closeBlocked?: boolean
  // Svitim (30. 11. 2026): zlute „Odeslat“ vpravo dole jako na pocitaci (pri otevrene odpovedi).
  canSend?: boolean
  sendDisabled?: boolean
  // Svitim (30. 11. 2026): rychle psani do chatu -- ID chatoveho ticketu, jinak nic.
  chatTicketId?: string
}>()

const emit = defineEmits<{
  reply: []
  save: []
  'ai-reply': []
  'close-ticket': []
  send: []
}>()

// Turn off transitions in test mode.
const bannerTransitionDuration = VITE_TEST_MODE ? 0 : { enter: 300, leave: 200 }

// Switch to instant scrolling in test mode as it may interfere with subsequent scroll actions in headless mode.
const behavior = VITE_TEST_MODE ? 'instant' : 'smooth'

const scrollDown = () => {
  window.scrollTo({ top: document.body.scrollHeight, behavior })
}
</script>

<template>
  <Transition
    :duration="bannerTransitionDuration"
    enter-from-class="translate-y-full"
    enter-active-class="translate-y-0"
    enter-to-class="-translate-y-1/3"
    leave-from-class="-translate-y-1/3"
    leave-active-class="translate-y-full"
    leave-to-class="translate-y-full"
  >
    <div
      v-if="!hidden"
      class="fixed bottom-0 z-10 bg-gray-600/90 px-2 pb-safe-1 text-white backdrop-blur-lg transition ltr:right-0 ltr:left-0 rtl:right-0 rtl:left-0"
    >
      <SvitimChatComposer v-if="chatTicketId" :ticket-id="chatTicketId" />
      <div class="relative flex flex-1 items-center gap-2 p-2">
        <div class="flex-1">
          <Transition
            :duration="bannerTransitionDuration"
            enter-from-class="rtl:translate-x-20 ltr:-translate-x-20"
            enter-to-class="rtl:-translate-x-0 ltr:translate-x-0"
            leave-from-class="rtl:-translate-x-0 ltr:translate-x-0"
            leave-to-class="rtl:translate-x-20 ltr:-translate-x-20"
          >
            <button
              v-if="canScrollDown"
              class="relative flex h-8 cursor-pointer items-center rounded-2xl bg-blue px-2 transition"
              :aria-label="
                newRepliesCount
                  ? $t('Scroll down to see %s new replies', newRepliesCount)
                  : $t('Scroll down')
              "
              @click="scrollDown"
            >
              <CommonIcon name="arrow-down" size="small" decorative />
              <span
                v-if="newRepliesCount"
                aria-hidden="true"
                data-test-id="new-replies-count"
                class="absolute top-0 z-10 h-4 min-w-[1rem] rounded-full bg-yellow px-1 text-center text-xs text-black ltr:ml-4 rtl:mr-4"
              >
                {{ newRepliesCount }}
              </span>
            </button>
          </Transition>
        </div>

        <div class="flex gap-2">
          <button
            v-if="canAiReply"
            type="button"
            class="flex items-center gap-1 rounded bg-[#7c3aed] px-3 py-1 text-base font-medium text-white select-none"
            :aria-label="$t('AI reply')"
            @click="emit('ai-reply')"
          >
            <CommonIcon name="smart-assist" size="small" decorative />
            <span class="whitespace-nowrap">AI</span>
          </button>
          <FormKit
            v-if="canReply"
            variant="secondary"
            input-class="flex gap-1 flex justify-center items-center font-medium text-base px-3 py-1 !text-white formkit-variant-secondary:bg-blue rounded select-none"
            type="button"
            @click.prevent="emit('reply')"
          >
            <div>
              <CommonIcon name="chat-right-text" size="small" decorative />
            </div>
            <!-- Svitim pro tebe (fork): kratky popisek, at se vejdou i AI a Uzavřít ticket. -->
            <span class="line-clamp-1 break-all">
              {{ newArticlePresent ? $t('Edit reply') : $t('Reply') }}
            </span>
          </FormKit>
          <button
            v-if="canClose"
            type="button"
            class="rounded px-3 py-1 text-base font-medium whitespace-nowrap text-black select-none"
            :class="closeBlocked ? 'bg-[#86efac]/50' : 'bg-[#86efac]'"
            data-test-id="svitim-close-ticket"
            @click="emit('close-ticket')"
          >
            {{ $t('Close ticket') }}
          </button>
          <button
            v-if="canSend"
            type="button"
            class="rounded bg-yellow px-4 py-1 text-base font-medium text-black select-none disabled:opacity-50"
            :disabled="sendDisabled"
            @click="emit('send')"
          >
            {{ $t('Send') }}
          </button>
          <!-- Svitim (30. 11. 2026): „Uložit“ v mobilu schovane -- pole ticketu se ukladaji sama,
               odpoved odesila „Odeslat“. -->
          <FormKit
            v-if="false && canSave"
            variant="submit"
            input-class="font-medium text-base px-4 py-1 !text-black formkit-variant-primary:bg-yellow rounded select-none"
            wrapper-class="flex justify-center items-center"
            type="button"
            form="form-ticket-edit"
            @click.prevent="emit('save')"
          >
            {{ $t('Save') }}
          </FormKit>
          <button v-if="formInvalid" @click="emit('save')">
            <span
              role="status"
              :aria-label="$t('Validation failed')"
              class="absolute bottom-7 h-5 w-5 cursor-pointer rounded-full bg-red text-center text-xs leading-5 text-black ltr:right-2 rtl:left-2"
            >
              <CommonIcon class="mx-auto h-5" name="close" size="tiny" decorative />
            </span>
          </button>
        </div>
      </div>
    </div>
  </Transition>
</template>
