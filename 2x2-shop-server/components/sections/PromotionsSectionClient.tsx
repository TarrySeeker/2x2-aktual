'use client'

import { Sparkles, Gift } from 'lucide-react'
import Button from '@/components/ui/Button'

export interface PromoView {
  id: number
  title: string
  body: string
  link_url: string | null
  link_text: string | null
}

export interface PromotionsSectionData {
  headline: string
  subheadline: string
  cta_text: string
  cta_url: string
}

const PROMO_GRADIENTS = [
  'from-orange-500 to-amber-400',
  'from-brand-orange to-red-500',
  'from-rose-500 to-orange-500',
  'from-cyan-600 to-emerald-500',
  'from-amber-500 to-yellow-400',
] as const

/**
 * Анимации (framer-motion, hover-particles, scale-bounce, glow-pulse,
 * progress-bar fill) полностью убраны 2026-05-12 по запросу клиента —
 * раздел теперь полностью статичный.
 */

function PromoCard({ promo, index }: { promo: PromoView; index: number }) {
  const Icon = Gift
  const gradient = PROMO_GRADIENTS[index % PROMO_GRADIENTS.length]

  return (
    <div className="group relative">
      <div className="relative overflow-hidden bg-white/5 backdrop-blur-sm border border-white/10 rounded-2xl p-6 md:p-8">
        <div className="relative flex items-start gap-5">
          <div
            className={`w-16 h-16 shrink-0 bg-gradient-to-br ${gradient} rounded-2xl flex items-center justify-center`}
          >
            <Icon className="w-8 h-8 text-white" />
          </div>

          <div className="flex-1">
            <p className="mt-1 text-xl font-black text-brand-orange md:text-2xl">{promo.title}</p>
            {promo.body && <p className="mt-2 text-sm text-white/75 md:text-base">{promo.body}</p>}
            {promo.link_url && (
              <Button
                href={promo.link_url}
                variant="outline"
                size="sm"
                className="mt-4 border-white/30 bg-transparent text-white hover:bg-white hover:text-brand-dark"
              >
                {promo.link_text || 'Подробнее'}
              </Button>
            )}
          </div>
        </div>
      </div>
    </div>
  )
}

export default function PromotionsSectionClient({
  section,
  promotions,
}: {
  section: PromotionsSectionData
  promotions: PromoView[]
}) {
  const ctaUrl = section.cta_url || '/contacts'

  if (promotions.length === 0) {
    // Без акций — секцию не рендерим (по решению клиента: акции редактируются
    // через админку, если их нет — нечего показывать).
    return null
  }

  return (
    <section className="section-padding bg-brand-dark relative overflow-hidden">
      <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_top,rgba(255,107,0,0.1),transparent_50%)]" />
      <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_bottom_right,rgba(255,107,0,0.06),transparent_50%)]" />

      <div className="container relative z-10">
        <div className="mb-12 flex flex-wrap items-center justify-center gap-3 sm:mb-16 sm:gap-4">
          <div className="text-3xl md:text-5xl font-black text-white text-center">
            {section.headline || 'Акции'}
          </div>
          <div className="w-12 h-12 md:w-14 md:h-14 bg-gradient-to-br from-brand-orange to-amber-400 rounded-xl flex items-center justify-center shadow-[0_0_30px_rgba(255,107,0,0.5)]">
            <Sparkles className="w-6 h-6 md:w-7 md:h-7 text-white" />
          </div>
        </div>

        {section.subheadline && (
          <p className="mx-auto mb-12 max-w-2xl text-center text-base text-white/70 sm:text-lg">
            {section.subheadline}
          </p>
        )}

        <div className="max-w-3xl mx-auto space-y-5 mb-16">
          {promotions.map((p, i) => (
            <PromoCard key={p.id} promo={p} index={i} />
          ))}
        </div>

        {section.cta_text && (
          <div className="relative flex justify-center">
            <Button href={ctaUrl} size="lg" className="text-lg px-14 py-5">
              {section.cta_text}
            </Button>
          </div>
        )}
      </div>
    </section>
  )
}
