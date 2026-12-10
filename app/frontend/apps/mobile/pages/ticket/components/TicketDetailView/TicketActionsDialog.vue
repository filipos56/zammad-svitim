<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { computed, toRef } from 'vue'
import { useRoute, useRouter } from 'vue-router'

import CommonUserAvatar from '#shared/components/CommonUserAvatar/CommonUserAvatar.vue'
import { useTicketSubscribe } from '#shared/entities/ticket/composables/useTicketSubscribe.ts'
import { useTicketView } from '#shared/entities/ticket/composables/useTicketView.ts'
import type { TicketById } from '#shared/entities/ticket/types.ts'
import { truthy } from '#shared/utils/helpers.ts'
import { NotificationTypes, useNotifications } from '#shared/components/CommonNotifications/index.ts'
import { getApolloClient } from '#shared/server/apollo/client.ts'
import gql from 'graphql-tag'

import CommonButtonGroup from '#mobile/components/CommonButtonGroup/CommonButtonGroup.vue'
import CommonDialog from '#mobile/components/CommonDialog/CommonDialog.vue'
import CommonSectionMenu from '#mobile/components/CommonSectionMenu/CommonSectionMenu.vue'
import CommonSectionMenuLink from '#mobile/components/CommonSectionMenu/CommonSectionMenuLink.vue'
import { useDialog, closeDialog } from '#mobile/composables/useDialog.ts'

import { useTicketsMerge } from '../../composable/useTicketsMerge.ts'

// TODO I think the complete dialog should not be available for none agent user (and maybe also for agents without write permission?)

interface Props {
  name: string
  ticket: TicketById
}

const props = defineProps<Props>()

const route = useRoute()
const router = useRouter()

const ticketReactive = toRef(props, 'ticket')
const { isTicketAgent, isTicketEditable } = useTicketView(ticketReactive)

const { autocompleteRef, gqlQuery, openMergeTicketsDialog } = useTicketsMerge(ticketReactive, () =>
  closeDialog(props.name),
)

const { isSubscribed, isSubscriptionLoading, canManageSubscription, toggleSubscribe } =
  useTicketSubscribe(ticketReactive)

// Svitim (Filip 10. 12. 2026): kos i v mobilu -- „Smazat“ = do slozky „Smazané“ (30 dni), u smazaneho
//   ticketu „Obnovit“. Stejne mutace jako na pocitaci (svitimRowActions.ts).
const svitimSmazany = computed(() => (props.ticket.tags || []).includes('smazáno'))
const SVITIM_KOS = gql`
  mutation ticketSvitimDelete($ticketId: ID!) {
    ticketSvitimDelete(ticketId: $ticketId) {
      success
    }
  }
`
const SVITIM_OBNOVIT = gql`
  mutation ticketSvitimRestore($ticketId: ID!) {
    ticketSvitimRestore(ticketId: $ticketId) {
      success
    }
  }
`
const svitimKos = async () => {
  const { notify } = useNotifications()
  const obnovit = svitimSmazany.value
  try {
    const r = await getApolloClient().mutate({
      mutation: obnovit ? SVITIM_OBNOVIT : SVITIM_KOS,
      variables: { ticketId: props.ticket.id },
      refetchQueries: ['ticket'],
    })
    const ok = obnovit ? r.data?.ticketSvitimRestore?.success : r.data?.ticketSvitimDelete?.success
    if (!ok) throw new Error('error')
    notify({
      id: 'svitim-kos',
      type: NotificationTypes.Success,
      message: obnovit ? __('Ticket restored.') : __('Ticket moved to the trash (Smazané).'),
    })
    closeDialog(props.name)
    if (!obnovit) {
      let cil = '/'
      try {
        cil = sessionStorage.getItem('svitim-prehled') || '/'
      } catch {
        cil = '/'
      }
      router.push(cil)
    }
  } catch {
    notify({ id: 'svitim-kos', type: NotificationTypes.Error, message: __('The action could not be performed.') })
  }
}

const topButtons = computed(() =>
  [
    {
      label: __('Merge tickets'),
      icon: 'merge',
      hidden: !isTicketEditable.value || !isTicketAgent.value,
      onAction: openMergeTicketsDialog,
    },
    {
      label: isSubscribed.value ? __('Unsubscribe') : __('Subscribe'),
      icon: isSubscribed.value ? 'notification-unsubscribed' : 'notification-subscribed',
      value: 'subscribe',
      hidden: !canManageSubscription.value,
      selected: isSubscribed.value,
      disabled: isSubscriptionLoading.value,
      onAction: toggleSubscribe,
    },
    {
      label: __('Ticket info'),
      icon: 'info',
      onAction() {
        const informationRoute = {
          name: 'TicketInformationDetails',
          params: {
            internalId: props.ticket.internalId,
          },
        }
        closeDialog(props.name)
        if (route.name !== informationRoute.name) {
          router.push(informationRoute)
        }
      },
    },
  ].filter(truthy),
)

const changeCustomerDialog = useDialog({
  name: 'ticket-change-customer',
  component: () =>
    import('#mobile/pages/ticket/components/TicketDetailView/TicketAction/TicketActionChangeCustomerDialog.vue'),
})

const showChangeCustomer = () => {
  if (!props.ticket) return

  changeCustomerDialog.open({
    name: changeCustomerDialog.name,
    ticket: ticketReactive,
  })
}
</script>

<template>
  <CommonDialog :name="name" :label="__('Ticket actions')">
    <div class="w-full px-3">
      <CommonButtonGroup class="py-6" mode="full" :options="topButtons" />
      <FormKit
        ref="autocompleteRef"
        type="autocomplete"
        outer-class="hidden"
        :label="__('Find a ticket')"
        :gql-query="gqlQuery"
        :action-label="__('Confirm merge')"
        :additional-query-params="{ exceptTicketInternalId: ticket.internalId }"
        :label-empty="__('Start typing to find the ticket to merge into.')"
        action-icon="merge"
      />
      <!-- Postponed
      <CommonSectionMenu>
        <CommonSectionMenuLink
          :label="__('Execute configured macros')"
          icon="macros"
          icon-bg="bg-green"
        />
      </CommonSectionMenu> -->
      <!-- Postponed
      <CommonSectionMenu>
        <CommonSectionMenuLink
          :label="__('History')"
          icon="history"
          icon-bg="bg-gray"
        />
      </CommonSectionMenu> -->
      <CommonSectionMenu v-if="isTicketEditable && isTicketAgent">
        <CommonSectionMenuLink
          :label="svitimSmazany ? __('Restore') : __('Delete ticket')"
          :icon="svitimSmazany ? 'arrow-left' : 'delete'"
          :icon-bg="svitimSmazany ? 'bg-green' : 'bg-red'"
          @click="svitimKos"
        />
      </CommonSectionMenu>
      <CommonSectionMenu v-if="isTicketEditable && isTicketAgent">
        <CommonSectionMenuLink :label="__('Change customer')" @click="showChangeCustomer">
          <template #icon>
            <CommonUserAvatar :entity="ticket.customer" size="small" />
          </template>
        </CommonSectionMenuLink>
      </CommonSectionMenu>
    </div>
  </CommonDialog>
</template>
