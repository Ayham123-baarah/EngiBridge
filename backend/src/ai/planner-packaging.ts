import type { Metadata } from './planner-matching.js';

// A numeric measurement, model suffix or listing stock count is never a pack
// size. Resolve only explicit, consistent counts in the public product data.
export function packSize(product: Metadata): number | null {
  const text = [
    product.name,
    ...(product.specifications ?? []),
    product.description ?? '',
  ]
    .join('\n')
    .normalize('NFKC')
    .toLowerCase()
    .replace(/[٠-٩۰-۹]/g, (d) => String(d.charCodeAt(0) & 15));
  const counts = new Set<number>();
  const marker =
    /\b(?:packs?|packets?|packages?|sets?|kits?|bundles?|lots?|assorted|assortment|pcs?|pieces?|multipack)\b|عبوة|حزمة|طقم|مجموعة|قطع|باكيت/iu;
  // Nested or mixed bundles do not establish the number of usable parts.
  if (
    /\b(?:assorted|assortment|mixed kit|kits?|packs of)\b|\d+\s*[×x]\s*\d+\s*(?:pcs|pieces)|متنوع/iu.test(
      text,
    )
  )
    return null;
  const rest = text.replace(
    /(?:\b(?:pack|bundle|set|lot|packet|package)\s+(?:listed as\s+|of\s+)|(?:عبوة|حزمة|طقم|مجموعة|باكيت)\s+(?:من\s+)?)(\d+)(?:\s*(?:pcs?\b|pieces?\b|قطع(?:ة)?))?|(?<![\p{L}\p{N}.])(\d+)\s*[- ]?\s*(?:pcs?\b|pieces?\b|pack\b|قطع(?:ة)?)/giu,
    (_, prefix: string | undefined, suffix: string | undefined) => {
      counts.add(Number(prefix ?? suffix));
      return ' ';
    },
  );
  if (counts.size > 1 || marker.test(rest)) return null;
  const [count] = counts;
  if (count !== undefined) return count >= 1 && count <= 10000 ? count : null;
  if (
    /\b(?:wires|resistors|leds|buzzers|jumpers|bulk|per meter|per metre)\b|أسلاك|اسلاك|مقاومات|بالمتر/iu.test(
      product.name,
    )
  )
    return null;
  return 1;
}
