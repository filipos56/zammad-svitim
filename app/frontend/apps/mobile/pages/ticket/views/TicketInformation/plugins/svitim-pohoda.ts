// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// Svitim pro tebe (fork, 22. 10. 2026): zalozka „Objednávky (Pohoda)“ i v mobilu, jen v Podpore.
import type { TicketInformationPlugin } from './index.ts'

export default <TicketInformationPlugin>{
  label: __('Orders (Pohoda)'),
  route: {
    path: 'pohoda',
    name: 'TicketInformationSvitimPohoda',
    component: () => import('../TicketInformationSvitimPohoda.vue'),
    meta: {
      requiresAuth: true,
      requiredPermission: ['ticket.agent'],
    },
  },
  condition: (ticket) => ticket?.group?.name === 'Podpora',
  order: 150,
}
