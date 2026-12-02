import { formatMoney } from '@/features/catalogue/money';

/* formatMoney does not handle negative amounts, and a loss is a real result here */
export function formatSigned(minor: number, currencyCode: string, minorUnits: number): string {
  return minor < 0
    ? `-${formatMoney(-minor, currencyCode, minorUnits)}`
    : formatMoney(minor, currencyCode, minorUnits);
}
