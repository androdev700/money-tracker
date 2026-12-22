import { describe, expect, it } from 'vitest';
import { defaultDay, monthWeeks } from '../../web/src/lib/weeks.ts';

const TODAY = '2026-10-14';
const dates = (week: { date: string }[]) => week.map((d) => d.date);

describe('monthWeeks', () => {
  it('starts weeks on Monday and pads with the neighbouring months', () => {
    const weeks = monthWeeks('2026-10', TODAY); // 1 Oct 2026 is a Thursday
    expect(weeks).toHaveLength(5);
    expect(dates(weeks[0])).toEqual(['2026-09-28', '2026-09-29', '2026-09-30', '2026-10-01', '2026-10-02', '2026-10-03', '2026-10-04']);
    expect(weeks[0].map((d) => d.inMonth)).toEqual([false, false, false, true, true, true, true]);
    expect(weeks[4].at(-1)!.date).toBe('2026-11-01');
  });

  it('marks only days after today as future', () => {
    const days = monthWeeks('2026-10', TODAY).flat();
    expect(days.find((d) => d.date === TODAY)!.future).toBe(false);
    expect(days.find((d) => d.future)!.date).toBe('2026-10-15');
  });

  it('needs no padding when the month fits whole weeks', () => {
    const weeks = monthWeeks('2027-02', TODAY); // Mon 1 Feb to Sun 28 Feb
    expect(weeks).toHaveLength(4);
    expect(weeks.flat().every((d) => d.inMonth)).toBe(true);
  });

  it('spans six weeks for a long month starting on a Sunday', () => {
    const weeks = monthWeeks('2026-03', TODAY);
    expect(weeks).toHaveLength(6);
    expect(weeks[0].at(-1)!.date).toBe('2026-03-01');
  });

  it('crosses years and leap days', () => {
    expect(monthWeeks('2027-01', TODAY)[0][0].date).toBe('2026-12-28');
    expect(monthWeeks('2028-02', TODAY).flat().filter((d) => d.inMonth)).toHaveLength(29);
  });
});

describe('defaultDay', () => {
  it('is today in the current month, spend or not', () => {
    expect(defaultDay('2026-10', [{ day: '2026-10-02', total: 500 }], TODAY)).toBe(TODAY);
  });

  it('is the last day with spend in a past month, whatever the order', () => {
    const byDay = [
      { day: '2026-09-21', total: 900 },
      { day: '2026-09-28', total: -500 },
      { day: '2026-09-03', total: 100 },
    ];
    expect(defaultDay('2026-09', byDay, TODAY)).toBe('2026-09-21');
  });

  it('is the last day of a past month without spend', () => {
    expect(defaultDay('2026-02', [], TODAY)).toBe('2026-02-28');
  });
});
