const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

export const MAX_SALE_LINES = 20;
export const MAX_SALE_QUANTITY = 50;

export type SaleLine = { variant_id: string; quantity: number };
export type SaleLines =
  { ok: true; lines: SaleLine[] } | { ok: false; problem: 'noitems' | 'saleinvalid' };

/* Reads the qty_<variant id> fields of the quick sale form. Empty and 0 mean not sold. */
export function parseSaleLines(formData: FormData): SaleLines {
  const lines: SaleLine[] = [];
  for (const [key, value] of formData.entries()) {
    if (!key.startsWith('qty_')) {
      continue;
    }
    const text = typeof value === 'string' ? value.trim() : '';
    if (text === '' || text === '0') {
      continue;
    }
    const id = key.slice(4);
    if (!UUID_PATTERN.test(id) || !/^\d{1,2}$/.test(text)) {
      return { ok: false, problem: 'saleinvalid' };
    }
    const quantity = Number(text);
    if (quantity < 1 || quantity > MAX_SALE_QUANTITY) {
      return { ok: false, problem: 'saleinvalid' };
    }
    lines.push({ variant_id: id, quantity });
  }
  if (lines.length === 0) {
    return { ok: false, problem: 'noitems' };
  }
  if (lines.length > MAX_SALE_LINES) {
    return { ok: false, problem: 'saleinvalid' };
  }
  return { ok: true, lines };
}
