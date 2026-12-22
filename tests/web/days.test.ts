import { describe, expect, it } from 'vitest';
import type { Txn } from '../../web/src/lib/api.ts';
import { activityLabel, barHeight, BAR_TRACK, dailyTotals, dayActivity, dayInWeek, resolveDay, scaleTop, shareOfMonth, signedRupees, weekRange } from '../../web/src/lib/days.ts';
import { monthWeeks } from '../../web/src/lib/weeks.ts';

const TODAY = '2026-10-14'; // Wednesday
const MIDDLE = 3;
const on = (day: string, total = 100) => ({ day: `2026-10-${day}`, total });

const txn = (over: Partial<Txn>): Txn =>
  ({ txn_at: '2026-10-13T10:00', amount_paise: 10_000, kind: 'spend', category_id: 1, category_icon: '🍜', duplicate_of: null, ...over }) as Txn;

describe('signedRupees', () => {
  it('puts a true minus before the rupee sign, and none on a rounded zero', () => {
    expect(signedRupees(123_456_700)).toBe('₹12,34,567');
    expect(signedRupees(-50_000)).toBe('−₹500');
    expect(signedRupees(-40)).toBe('₹0');
  });
});

describe('resolveDay', () => {
  it('keeps a selectable day of the month', () => {
    expect(resolveDay('2026-10', '2026-10-03', [], TODAY)).toBe('2026-10-03');
  });

  it.each([null, '2026-10-15', '2026-09-30', 'nonsense'])('falls back to the default day for %s', (day) => {
    expect(resolveDay('2026-10', day, [], TODAY)).toBe(TODAY);
  });
});

describe('dayInWeek', () => {
  const [first, second] = monthWeeks('2026-10', TODAY); // 1-7 and 8-14 Oct

  it('prefers the active day nearest the same weekday, refunds included', () => {
    expect(dayInWeek(second, MIDDLE, [on('09'), on('14')])).toBe('2026-10-09');
    expect(dayInWeek(second, MIDDLE, [on('09'), on('12', -100)])).toBe('2026-10-12');
  });

  it('keeps the weekday when the week is quiet, clamped to days that can be selected', () => {
    expect(dayInWeek(first, MIDDLE, [])).toBe('2026-10-04');
    expect(dayInWeek(monthWeeks('2026-09', TODAY)[0], MIDDLE, [])).toBe('2026-09-01');
  });

  it('is null for a week still to come, or past the end of the month', () => {
    expect(dayInWeek(monthWeeks('2026-11', TODAY)[0], MIDDLE, [])).toBeNull();
    expect(dayInWeek(undefined, MIDDLE, [])).toBeNull();
  });
});

describe('dailyTotals', () => {
  it('runs from the 1st to today, filling quiet days with zero', () => {
    const totals = dailyTotals('2026-10', [on('02', 500), on('14', -200)], TODAY);
    expect(totals).toHaveLength(14);
    expect([totals[0], totals[1], totals[13]]).toEqual([0, 500, -200]);
  });

  it('covers the whole of a past month and none of a future one', () => {
    expect(dailyTotals('2026-09', [], TODAY)).toHaveLength(30);
    expect(dailyTotals('2026-11', [], TODAY)).toEqual([]);
  });
});

describe('dayActivity', () => {
  it('ignores other days, excluded transactions and duplicates', () => {
    const a = dayActivity('2026-10-13', [txn({}), txn({ kind: 'excluded' }), txn({ duplicate_of: 7 }), txn({ txn_at: '2026-10-12T10:00' })]);
    expect(activityLabel(a)).toBe('1 purchase');
  });

  it('counts refunds apart and nets them off when ranking categories', () => {
    const a = dayActivity('2026-10-13', [
      txn({ category_id: 2, category_icon: '🛒', amount_paise: 90_000 }),
      txn({ category_id: 2, category_icon: '🛒', amount_paise: 85_000, kind: 'refund' }),
      txn({}),
    ]);
    expect(activityLabel(a)).toBe('2 purchases, 1 refund');
    expect(a.top).toEqual({ icon: '🍜' });
  });

  it('names the refunded category on a net refund day', () => {
    const a = dayActivity('2026-10-13', [txn({}), txn({ category_id: 2, category_icon: '🛒', amount_paise: 90_000, kind: 'refund' })]);
    expect(a.top).toEqual({ icon: '🛒' });
  });

  it('tells an uncategorised top spend from a day with nothing', () => {
    expect(dayActivity('2026-10-13', [txn({ category_id: null, category_icon: null })]).top).toEqual({ icon: null });
    expect(dayActivity('2026-10-13', [])).toEqual({ purchases: 0, refunds: 0, top: null });
  });
});

describe('shareOfMonth', () => {
  it('rounds without claiming none or all of the month', () => {
    expect(shareOfMonth(3, 100)).toBe('3%');
    expect(shareOfMonth(1, 1000)).toBe('<1%');
    expect(shareOfMonth(999, 1000)).toBe('>99%');
    expect(shareOfMonth(1000, 1000)).toBe('100%');
  });

  it('has no answer when refunds break the maths', () => {
    expect(shareOfMonth(100, 0)).toBeNull();
    expect(shareOfMonth(100, -500)).toBeNull();
    expect(shareOfMonth(-100, 500)).toBeNull();
    expect(shareOfMonth(600, 500)).toBeNull();
  });
});

describe('barHeight', () => {
  it('is linear, with a floor for small days and a stub for none', () => {
    expect(barHeight(1000, 1000)).toBe(BAR_TRACK);
    expect(barHeight(500, 1000)).toBe(BAR_TRACK / 2);
    expect(barHeight(1, 1000)).toBe(10);
    expect(barHeight(0, 1000)).toBe(barHeight(-500, 1000));
  });
});

describe('scaleTop', () => {
  it('is the biggest day when nothing towers over the rest', () => {
    expect(scaleTop([200, 100, 0, -50, 150])).toBe(200);
    expect(scaleTop([])).toBe(1);
  });

  it('puts rent-sized days off the scale, even two of them', () => {
    const usual = [900, 1000, 400, 300, 500, 600, 800];
    expect(scaleTop([52_000, ...usual])).toBe(1250);
    expect(scaleTop([52_000, 48_000, ...usual])).toBe(1250);
    expect(barHeight(52_000, 1250)).toBe(BAR_TRACK);
    expect(barHeight(1000, 1250)).toBe(BAR_TRACK * 0.8);
  });

  it('needs three days to tell what is usual', () => {
    expect(scaleTop([52_000, 300])).toBe(52_000);
    expect(scaleTop([52_000, 300, 400])).toBe(500);
  });
});

describe('weekRange', () => {
  it('stays inside the month', () => {
    const range = (month: string, i: number) => weekRange(monthWeeks(month, TODAY).at(i)!);
    expect(range('2026-10', 0)).toBe('1 – 7 Oct');
    expect(range('2026-10', 1)).toBe('8 – 14 Oct');
    expect(range('2026-09', 0)).toBe('1 – 2 Sept');
  });
});
