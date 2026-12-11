// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// Svitim pro tebe (fork, 22. 10. 2026): detail ticketu v mobilu funkcne stejne jako na pocitaci
// (TicketDetailViewContent.vue v desktopu, Filip 19. 10. a 22. 10. 2026):
// - „Uzavřít ticket“ jde, az kdyz jsou vyplnene stitky (jen skupina Podpora, stejna pole jako
//   Core Workflow „Brána štítků při zavírání ticketu“),
// - zmeny poli ticketu (vlastnik, priorita, stitky…) se ukladaji samy hned po zmene,
// - „Odpověď od AI“ vlozi navrh do odpovedi jednim klepnutim.

import { useDebounceFn } from '@vueuse/core'
import { cloneDeep } from 'lodash-es'
import { computed, nextTick, ref, watch, type ComputedRef, type Ref, type ShallowRef } from 'vue'

import { NotificationTypes, useNotifications } from '#shared/components/CommonNotifications/index.ts'
import type { FormRef, FormSubmitData, FormValues } from '#shared/components/Form/types.ts'
import type { useForm } from '#shared/components/Form/useForm.ts'
import { useConfirmation } from '#shared/composables/useConfirmation.ts'
import type { TicketById, TicketUpdateFormData } from '#shared/entities/ticket/types.ts'
import type { TicketArticlePerformOptions } from '#shared/entities/ticket-article/action/plugins/types.ts'
import { EnumUserErrorException } from '#shared/graphql/types.ts'
import UserError from '#shared/errors/UserError.ts'

const SKUPINA_PODPORA = 2
const STAV_UZAVRENO = 4
const STITKY = [
  'stav_zakaznika',
  'tema',
  'dotaz_pred_nakupem',
  'typ_produktu',
  'zna_pojem',
  'typ_chytreho_osvetleni',
]
const MIMO_AUTOSAVE = new Set(['article', 'shared_draft_id', 'isDefaultFollowUpStateSet'])

interface Options {
  poUzavreni?: () => void
  ticket: ComputedRef<TicketById | undefined>
  form: ShallowRef<FormRef | undefined>
  formApi: Pick<
    ReturnType<typeof useForm>,
    | 'values'
    | 'isDisabled'
    | 'updateFieldValues'
    | 'formReset'
    | 'triggerFormUpdater'
    | 'waitForFormSettled'
    | 'isFormUpdaterRunning'
  >
  newTicketArticlePresent: Ref<boolean>
  editTicket: (
    data: FormSubmitData<TicketUpdateFormData>,
    meta?: { skipValidators?: EnumUserErrorException[] },
  ) => Promise<{ ticketUpdate?: { ticket?: unknown } | null } | undefined>
  buildTicketResetValues: (ticket: TicketById) => FormValues
  openReplyForm: TicketArticlePerformOptions['openReplyForm']
  submitForm: () => void
}

// Svitim (Filip 10. 12. 2026): od zmeny pole do ulozeni vrstva se spinnerem (TicketInformationDetails).
export const svitimUkladaMobil = ref(false)

export const useSvitimTicketDetail = (options: Options) => {
  const { ticket, formApi } = options
  const { values } = formApi
  const { notify } = useNotifications()

  const stitkyVyplnene = computed(() => {
    const v = (values.value || {}) as Record<string, unknown>
    if (Number(v.group_id) !== SKUPINA_PODPORA) return true
    // Svitim (10. 12. 2026): u Objednávek a Comgate se štítky neřeší (Filip).
    if (ticket.value?.tags?.includes('objednávky a comgate')) return true
    return STITKY.every((pole) => {
      const hodnota = v[pole]
      return Array.isArray(hodnota)
        ? hodnota.length > 0
        : hodnota !== undefined && hodnota !== null && hodnota !== ''
    })
  })

  const uzavritTicket = async () => {
    formApi.updateFieldValues({ state_id: STAV_UZAVRENO })
    await nextTick()
    options.submitForm()
  }

  // --- Automaticke ukladani poli ticketu (jako na pocitaci) ---------------------------------
  let ukladam = false
  let posledniReset = 0
  let zaklad = ''
  const otisk = () =>
    JSON.stringify(
      Object.entries((values.value || {}) as Record<string, unknown>)
        .filter(([pole]) => !MIMO_AUTOSAVE.has(pole))
        .sort(([a], [b]) => a.localeCompare(b)),
    )
  const zapamatujZaklad = () => {
    setTimeout(() => {
      zaklad = otisk()
    }, 1500)
  }

  const ulozPanel = useDebounceFn(async () => {
    if (!options.form.value?.formNode || !ticket.value || formApi.isDisabled.value || ukladam) return
    if (Date.now() - posledniReset < 2500 || !zaklad || otisk() === zaklad) {
      svitimUkladaMobil.value = false
      return
    }

    const data = cloneDeep(values.value) as Record<string, unknown>
    // Kdyz je rozepsana odpoved, pole se ulozi az s jejim odeslanim (v mobilu je odpoved v okne;
    // Zammad pri otevreni odpovedi sam meni stav new -> open a to se nema ukladat bokem).
    if (data.article || options.newTicketArticlePresent.value) {
      svitimUkladaMobil.value = false
      return
    }
    const rozepsanaOdpoved = data.article
    delete data.article
    // Sdileny navrh (AI) se pri ulozeni poli nesmi „spotrebovat“.
    delete data.shared_draft_id

    ukladam = true
    const bylUzavreny = ticket.value?.state?.stateType?.name === 'closed'
    try {
      const result = await options.editTicket(data as FormSubmitData<TicketUpdateFormData>, {
        skipValidators: Object.values(EnumUserErrorException),
      })
      // Svitim (11. 12. 2026): predano do osobni skupiny kolegy -- ticket uz nevidim, zpet na prehled.
      if (result?.ticketUpdate && !result.ticketUpdate.ticket) {
        notify({
          id: 'svitim-autosave',
          type: NotificationTypes.Success,
          message: __('Ticket byl předán do osobní skupiny kolegy.'),
        })
        options.poUzavreni?.()
        return
      }
      if (result?.ticketUpdate?.ticket && ticket.value) {
        notify({ id: 'svitim-autosave', type: NotificationTypes.Success, message: __('Saved.') })
        // Svitim (8. 12. 2026): ticket se timto ulozenim uzavrel -> zpet na prehled jako na PC.
        if (!bylUzavreny && result.ticketUpdate.ticket.state?.stateType?.name === 'closed') {
          options.poUzavreni?.()
          return
        }
        posledniReset = Date.now()
        zapamatujZaklad()
        await nextTick()
        formApi.formReset(
          {
            object: ticket.value,
            values: {
              ...options.buildTicketResetValues(ticket.value),
              ...(rozepsanaOdpoved ? { article: rozepsanaOdpoved as FormValues } : {}),
            },
          },
          { resetFlags: false },
        )
      }
    } catch (error) {
      // Svitim (11. 12. 2026): chybu (napr. predani uzavreneho ticketu) ukazat, ne spolknout.
      if (error instanceof UserError) {
        notify({
          id: 'svitim-autosave',
          type: NotificationTypes.Error,
          message: error.getFirstErrorMessage(),
        })
      }
    } finally {
      ukladam = false
      svitimUkladaMobil.value = false
    }
  }, 900)

  // Zaklad se bere po nacteni ticketu a po kazdem ulozeni (i odeslani odpovedi).
  watch(
    () => ticket.value?.updatedAt,
    () => {
      posledniReset = Date.now()
      zapamatujZaklad()
    },
    { immediate: true },
  )
  watch(
    values,
    () => {
      svitimUkladaMobil.value =
        ukladam ||
        (!!zaklad &&
          !formApi.isDisabled.value &&
          !options.newTicketArticlePresent.value &&
          Date.now() - posledniReset >= 2500 &&
          otisk() !== zaklad)
      ulozPanel()
    },
    { deep: true },
  )

  // --- Odpoved od AI jednim klepnutim -------------------------------------------------------
  const { waitForConfirmation } = useConfirmation()

  const aiNavrh = computed(() => ticket.value?.sharedDraftZoomId || undefined)

  const vlozitAiNavrh = async () => {
    const sharedDraftId = aiNavrh.value
    if (!sharedDraftId) return

    if (options.newTicketArticlePresent.value) {
      const confirmed = await waitForConfirmation(
        __('There is existing content. Do you want to overwrite it?'),
        {
          headerTitle: __('Apply draft'),
          buttonLabel: __('Overwrite content'),
          buttonVariant: 'danger',
        },
      )
      if (!confirmed) return
    }

    await options.openReplyForm({
      articleType: ticket.value?.createArticleType?.name === 'chat' ? 'chat' : 'email',
    })
    // Otevreni odpovedi spusti vlastni aktualizaci formulare ze serveru; navrh se vlozi az
    // po ni, jinak by se pozadavek s ni srazil a vlozil by se jen podpis (test 22. 10.).
    await nextTick()
    await formApi.waitForFormSettled()
    for (let i = 0; i < 30 && formApi.isFormUpdaterRunning.value; i += 1) {
      // eslint-disable-next-line no-await-in-loop
      await new Promise((resolve) => setTimeout(resolve, 100))
    }
    formApi.triggerFormUpdater({
      additionalParams: { sharedDraftId, draftType: 'detail-view' },
    })
  }

  return { stitkyVyplnene, uzavritTicket, aiNavrh, vlozitAiNavrh }
}
