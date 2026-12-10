// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

import mainInitializeRouter from '#shared/router/index.ts'
import type { InitializeAppRouter, RoutesModule } from '#shared/types/router.ts'

import transitionViewGuard from './guards/before/viewTransition.ts'

import type { App } from 'vue'
import type { RouteRecordRaw } from 'vue-router'

const routeModules: Record<string, RoutesModule> = import.meta.glob(
  ['../pages/*/routes.ts', '../pages/*/routes/*.ts'],
  { eager: true },
)

const mainRoutes: Array<RouteRecordRaw> = []
const childRoutes: Array<RouteRecordRaw> = []

const names = new Set<string | symbol>()

const handleRoutes = (routes: Array<RouteRecordRaw>, isMainRoute = false) => {
  if (isMainRoute) {
    mainRoutes.push(...routes)
  } else {
    childRoutes.push(...routes)
  }

  if (import.meta.env.PROD) return

  // for debugging routes, vue-router doesn't do this automatically
  routes.forEach((route) => {
    if (!route.name) return

    if (names.has(route.name)) {
      console.error(`Duplicate route name: ${String(route.name)} for ${route.path}`)
    } else {
      names.add(route.name)
    }
  })
}

Object.values(routeModules).forEach((module: RoutesModule) => {
  const defaultExport = module.default
  const { isMainRoute } = module

  handleRoutes(Array.isArray(defaultExport) ? defaultExport : [defaultExport], isMainRoute)
})

export const routes: Array<RouteRecordRaw> = [
  ...mainRoutes,
  {
    path: '/',
    name: 'Main',
    props: true,
    component: () => import('#mobile/components/layout/LayoutMain.vue'),
    children: childRoutes,
  },
]

// Svitim (Filip 10. 12. 2026): zapamatovat posledni prehled (nebo uvodni stranku), ze ktereho
//   operator otevrel ticket -- po „Uzavřít ticket“ se vraci presne tam (jako na PC).
const svitimZapamatujPrehled = (to: { path: string; fullPath: string }) => {
  if (to.path === '/' || to.path.startsWith('/tickets/view')) {
    try {
      sessionStorage.setItem('svitim-prehled', to.fullPath)
    } catch {
      // soukromy rezim prohlizece -- bez zapamatovani
    }
  }
}

const initializeRouter: InitializeAppRouter = (app: App) => {
  return mainInitializeRouter(app, routes, [transitionViewGuard], [svitimZapamatujPrehled], 'mobile')
}

export default initializeRouter
