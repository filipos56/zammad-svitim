// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// Svitim pro tebe (fork, Filip 1. 12. 2026): ktere PDF je prave otevrene v nahledu pres celou
// obrazovku (SvitimPdfPreview.vue v AppDesktop). null = nahled zavreny.
import { ref } from 'vue'

export interface SvitimPdfSoubor {
  fileId: string
  fileType: string
  fileName: string
}

export const svitimPdfNahled = ref<SvitimPdfSoubor | null>(null)
