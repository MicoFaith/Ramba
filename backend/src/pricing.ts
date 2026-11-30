import type { Category, Condition } from './store.js';

/**
 * Price rules for items people post, so prices stay affordable and realistic.
 *
 * Each category has a usual price range for a NEW item (to buy) and a usual daily rent. Used items
 * are priced as a share of that, depending on their condition. The app shows the usual range while
 * someone types, and the server refuses prices far above it. Change the numbers here.
 */
interface Band {
  label: string;
  /** Usual price of a new item, in FRW. */
  newLow: number;
  newHigh: number;
  /** Usual rent per day, in FRW. */
  rentLow: number;
  rentHigh: number;
}

const bands: Record<Category, Band> = {
  living_room: { label: 'living room items', newLow: 60_000, newHigh: 400_000, rentLow: 2_000, rentHigh: 12_000 },
  bedroom: { label: 'bedroom items', newLow: 40_000, newHigh: 350_000, rentLow: 1_500, rentHigh: 8_000 },
  dining: { label: 'dining items', newLow: 30_000, newHigh: 300_000, rentLow: 500, rentHigh: 8_000 },
  storage: { label: 'storage items', newLow: 50_000, newHigh: 350_000, rentLow: 1_500, rentHigh: 8_000 },
  equipment: { label: 'equipment', newLow: 20_000, newHigh: 800_000, rentLow: 3_000, rentHigh: 30_000 },
};

/** How much of the new price a used item is usually worth. */
const saleShare: Record<Condition, number> = { new: 1, like_new: 0.8, good: 0.6, fair: 0.4 };
/** Rent drops less with age than the sale price does. */
const rentShare: Record<Condition, number> = { new: 1, like_new: 0.9, good: 0.8, fair: 0.6 };

/** Nobody may ask more than this many times the top of the usual range. */
const HARD_CAP = 1.5;
const MIN_SALE_FRW = 2_000;
const MIN_RENT_FRW = 500;
const DEPOSIT_MIN_DAYS = 2;
const DEPOSIT_SUGGESTED_DAYS = 8;
const DEPOSIT_MAX_DAYS = 15;
const DEPOSIT_MAX_FRW = 500_000;

export type PricedKind = 'sale' | 'rent';

export interface PriceGuide {
  kind: PricedKind;
  category: Category;
  condition: Condition;
  /** Lowest and highest price we accept (per day when renting). */
  minFrw: number;
  maxFrw: number;
  /** The usual range, shown to the seller as a hint. */
  suggestedMinFrw: number;
  suggestedMaxFrw: number;
  /** Only for rentals: the deposit is a number of days of rent. */
  depositRule?: { minDays: number; maxDays: number; suggestedDays: number; maxFrw: number };
  feePercent: number;
}

/** Rounds to a tidy number people would actually type. */
function tidy(value: number): number {
  const step = value >= 100_000 ? 5_000 : value >= 10_000 ? 1_000 : 500;
  return Math.max(step, Math.round(value / step) * step);
}

export function priceGuide(
  kind: PricedKind,
  category: Category,
  condition: Condition,
  feePercent: number,
): PriceGuide {
  const band = bands[category];
  if (kind === 'sale') {
    const share = saleShare[condition];
    return {
      kind,
      category,
      condition,
      minFrw: MIN_SALE_FRW,
      maxFrw: tidy(band.newHigh * share * HARD_CAP),
      suggestedMinFrw: tidy(band.newLow * share),
      suggestedMaxFrw: tidy(band.newHigh * share),
      feePercent,
    };
  }
  const share = rentShare[condition];
  const max = tidy(band.rentHigh * share * HARD_CAP);
  return {
    kind,
    category,
    condition,
    minFrw: MIN_RENT_FRW,
    maxFrw: max,
    suggestedMinFrw: tidy(band.rentLow * share),
    suggestedMaxFrw: tidy(band.rentHigh * share),
    depositRule: {
      minDays: DEPOSIT_MIN_DAYS,
      maxDays: DEPOSIT_MAX_DAYS,
      suggestedDays: DEPOSIT_SUGGESTED_DAYS,
      maxFrw: DEPOSIT_MAX_FRW,
    },
    feePercent,
  };
}

/** The deposit allowed for a given daily price: 2 to 15 days of rent, up to FRW 500,000. */
export function depositRange(rentPerDayFrw: number): { minFrw: number; maxFrw: number; suggestedFrw: number } {
  const minFrw = rentPerDayFrw * DEPOSIT_MIN_DAYS;
  const maxFrw = Math.max(minFrw, Math.min(rentPerDayFrw * DEPOSIT_MAX_DAYS, DEPOSIT_MAX_FRW));
  return { minFrw, maxFrw, suggestedFrw: Math.min(tidy(rentPerDayFrw * DEPOSIT_SUGGESTED_DAYS), maxFrw) };
}

const frw = (n: number) => `FRW ${n.toLocaleString('en-US')}`;
const conditionWords: Record<Condition, string> = {
  new: 'new',
  like_new: 'like-new',
  good: 'used',
  fair: 'worn',
};

export interface PriceCheck {
  kind: PricedKind;
  category: Category;
  condition: Condition;
  priceFrw: number;
  rentPerDayFrw: number;
  depositFrw: number;
}

/** Returns a plain-language reason when the prices are not allowed, or null when they are fine. */
export function checkPrices(input: PriceCheck, feePercent: number): string | null {
  const guide = priceGuide(input.kind, input.category, input.condition, feePercent);
  const label = bands[input.category].label;
  const words = conditionWords[input.condition];

  if (input.kind === 'sale') {
    if (input.priceFrw < guide.minFrw) return `Set a price of at least ${frw(guide.minFrw)}.`;
    if (input.priceFrw > guide.maxFrw) {
      return (
        `${frw(input.priceFrw)} is too high. Most ${words} ${label} sell for ` +
        `${frw(guide.suggestedMinFrw)} to ${frw(guide.suggestedMaxFrw)}. ` +
        `The most we allow is ${frw(guide.maxFrw)}, so prices stay fair for buyers.`
      );
    }
    return null;
  }

  if (input.rentPerDayFrw < guide.minFrw) return `Set a daily price of at least ${frw(guide.minFrw)}.`;
  if (input.rentPerDayFrw > guide.maxFrw) {
    return (
      `${frw(input.rentPerDayFrw)} a day is too high. Most ${words} ${label} rent for ` +
      `${frw(guide.suggestedMinFrw)} to ${frw(guide.suggestedMaxFrw)} a day. ` +
      `The most we allow is ${frw(guide.maxFrw)} a day.`
    );
  }
  const range = depositRange(input.rentPerDayFrw);
  if (input.depositFrw < range.minFrw || input.depositFrw > range.maxFrw) {
    return (
      `The deposit should be between ${frw(range.minFrw)} (2 days of rent) and ${frw(range.maxFrw)} ` +
      `(${DEPOSIT_MAX_DAYS} days of rent, up to ${frw(DEPOSIT_MAX_FRW)}). We suggest ${frw(range.suggestedFrw)}.`
    );
  }
  return null;
}
