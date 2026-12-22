import { describe, expect, it } from 'vitest';
import { artId } from '../../web/src/lib/art.ts';

describe('artId', () => {
  it('gives every seeded icon its own drawing', () => {
    expect(['🍜', '🛒', '🏠', '🚗', '⛽', '🛍️', '💊', '👤', '🍺'].map(artId)).toEqual([
      'food', 'groceries', 'home', 'vehicle', 'fuel', 'shopping', 'health', 'personal', 'drinks',
    ]);
  });

  it('ignores the emoji variation selector', () => {
    expect(artId('\u{1F6CD}')).toBe('shopping');
    expect(artId('\u{1F6CD}\uFE0F')).toBe('shopping');
    expect(artId('\u26FD\uFE0F')).toBe('fuel');
  });

  it('draws the question tag when there is no icon', () => {
    expect(artId(null)).toBe('uncategorised');
    expect(artId(undefined)).toBe('uncategorised');
  });

  it('leaves any other icon to its emoji', () => {
    for (const icon of ['🏡', '🍕', '🛵', '❔', '⇄', 'food', 'constructor']) expect(artId(icon)).toBeNull();
  });
});
