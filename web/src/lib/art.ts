export type ArtId = 'food' | 'groceries' | 'home' | 'vehicle' | 'fuel' | 'shopping' | 'health' | 'personal' | 'drinks' | 'uncategorised';

const SEEDED = new Map<string, ArtId>([
  ['🍜', 'food'],
  ['🛒', 'groceries'],
  ['🏠', 'home'],
  ['🚗', 'vehicle'],
  ['⛽', 'fuel'],
  ['🛍', 'shopping'],
  ['💊', 'health'],
  ['👤', 'personal'],
  ['🍺', 'drinks'],
]);

/** Only the seeded emoji have a drawing, so anyone who picks another icon sees the icon they picked. */
export function artId(icon: string | null | undefined): ArtId | null {
  if (!icon) return 'uncategorised';
  return SEEDED.get(icon.replaceAll('\uFE0F', '')) ?? null;
}
