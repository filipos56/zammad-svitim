// Copyright (C) 2012-2025 Zammad Foundation, https://zammad-foundation.org/

// Svitim (Filip 8.–9. 12. 2026): cela citace predchozi zpravy v odpovedi je sbalena na par radku,
//   aby se k tlacitku Odeslat nemuselo dlouho scrollovat. Text citace se odesila cely, skryva se jen
//   v editoru. Tlacitko „Zobrazit celou citaci“ / „Skrýt citaci“ (pseudo-prvek ::after na konci
//   citace, styl v svitimCitace.css) ji rozbali / sbali. Spolecne pro PC i mobil.

import { computed, onBeforeUnmount, onMounted, ref, type Ref } from 'vue'

import './svitimCitace.css'

export const useSvitimCitace = (koren: Ref<HTMLElement | null | undefined>) => {
  const citaceSbalena = ref(true)
  const maCitaci = ref(false)
  let hlidac: MutationObserver | null = null

  // Barva pozadi editoru (svetly/tmavy rezim, PC/mobil) -- pod tlacitkem je jeji prechod, aby
  //   useknuty text citace neprosvital kolem tlacitka.
  const nastavPozadi = (citace: Element) => {
    let el: Element | null = citace
    while (el) {
      const bg = getComputedStyle(el).backgroundColor
      if (bg && bg !== 'transparent' && !/rgba\(.*,\s*0\)$/.test(bg)) {
        koren.value?.style.setProperty('--svitim-citace-bg', bg)
        return
      }
      el = el.parentElement
    }
  }
  const zkontrolujCitaci = () => {
    const citace = koren.value?.querySelector('.ProseMirror > blockquote')
    maCitaci.value = !!citace
    if (citace) nastavPozadi(citace)
  }

  onMounted(() => {
    if (!koren.value) return
    hlidac = new MutationObserver(zkontrolujCitaci)
    hlidac.observe(koren.value, { childList: true, subtree: true })
    zkontrolujCitaci()
  })
  onBeforeUnmount(() => hlidac?.disconnect())

  // Sbalena = klik/tuknuti kamkoli do citace rozbali, rozbalena = klik na spodni tlacitko sbali.
  const prepniPriKliku = (e: MouseEvent) => {
    if (!maCitaci.value) return
    const citace = (e.target as HTMLElement | null)?.closest?.('.ProseMirror > blockquote')
    if (!citace) return
    if (citaceSbalena.value) {
      citaceSbalena.value = false
      return
    }
    if (e.clientY > citace.getBoundingClientRect().bottom - 44) {
      e.preventDefault()
      citaceSbalena.value = true
    }
  }

  const stavCitace = computed(() =>
    maCitaci.value ? (citaceSbalena.value ? 'sbalena' : 'rozbalena') : undefined,
  )

  return { stavCitace, prepniPriKliku }
}
