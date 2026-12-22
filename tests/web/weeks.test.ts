import { describe, expect, it } from 'vitest';
import { defaultDay, monthWeeks } from '../../web/src/lib/weeks.ts';

const TODAY = '2026-10-14';
const dates = (week: { date: string }[]) => week.map((d) => d.date);

describe('monthWeeks', () => {
  it('ends on today in the current month, so no slot is still to come', () => {
    const weeks = monthWeeks('2026-10', '2026-10-17');
    expect(weeks).toHaveLength(3);
    expect(dates(weeks[2])).toEqual(['2026-10-11', '2026-10-12', '2026-10-13', '2026-10-14', '2026-10-15', '2026-10-16', '2026-10-17']);
    expect(weeks.flat().some((d) => d.future)).toBe(false);
  });

  it('pads before the 1st with the previous month', () => {
    const [week] = monthWeeks('2026-10', '2026-10-02');
    expect(dates(week)).toEqual(['2026-09-26', '2026-09-27', '2026-09-28', '2026-09-29', '2026-09-30', '2026-10-01', '2026-10-02']);
    expect(week.map((d) => d.inMonth)).toEqual([false, false, false, false, false, true, true]);
  });

  it('ends a past month on its last day', () => {
    const weeks = monthWeeks('2026-09', TODAY);
    expect(weeks).toHaveLength(5);
    expect(weeks.flat().at(-1)!.date).toBe('2026-09-30');
  });

  it('marks a month still to come as future', () => {
    expect(monthWeeks('2027-02', TODAY).flat().every((d) => d.inMonth && d.future)).toBe(true);
  });

  it('crosses years and leap days', () => {
    expect(monthWeeks('2026-01', TODAY)[0][0].date).toBe('2025-12-28');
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
