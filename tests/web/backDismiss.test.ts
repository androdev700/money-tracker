import { beforeEach, describe, expect, it, vi } from 'vitest';
import { createSheetStack } from '../../web/src/lib/backDismiss.ts';

type Entry = { state: any; url: string };

/** Session history as browsers do it: `go` is asynchronous, `pushState` drops forward entries. */
function fakeWindow(entries: Entry[] = [{ state: null, url: '/' }]) {
  let index = entries.length - 1;
  const listeners: (() => void)[] = [];
  const history = {
    get state() {
      return entries[index].state;
    },
    pushState(state: any, _: string, url = entries[index].url) {
      entries.splice(++index, Infinity, { state, url });
    },
    replaceState(state: any, _: string, url = entries[index].url) {
      entries[index] = { state, url };
    },
    go: vi.fn((n: number) => {
      setTimeout(() => {
        if (!entries[index + n]) throw new Error('left the app');
        index += n;
        listeners.forEach((fn) => fn());
      });
    }),
  };
  return {
    win: { history, addEventListener: (_: string, fn: () => void) => listeners.push(fn) } as unknown as Window,
    history,
    entries,
    at: () => index,
    url: () => entries[index].url,
    depth: () => entries[index].state?.sheets ?? 0,
  };
}

const settled = () => new Promise((r) => setTimeout(r, 5));

let w: ReturnType<typeof fakeWindow>;
let stack: ReturnType<typeof createSheetStack>;

/** A mounted sheet: dismissing it unmounts it, as the components do. */
function open() {
  const sheet = { onDismiss: vi.fn(() => sheet.close()), close: () => {} };
  sheet.close = stack.add(sheet.onDismiss);
  return sheet;
}
const back = () => {
  w.history.go(-1);
  w.history.go.mockClear();
};

beforeEach(() => {
  w = fakeWindow();
  stack = createSheetStack(w.win);
});

describe('one sheet', () => {
  it('adds an entry, and Back dismisses it without going further', async () => {
    const sheet = open();
    await settled();
    expect([w.at(), w.depth()]).toEqual([1, 1]);
    back();
    await settled();
    expect(sheet.onDismiss).toHaveBeenCalledTimes(1);
    expect(w.at()).toBe(0);
    expect(w.history.go).not.toHaveBeenCalled();
  });

  it('removes the entry when closed any other way', async () => {
    const sheet = open();
    await settled();
    sheet.close();
    await settled();
    expect(w.at()).toBe(0);
    expect(sheet.onDismiss).not.toHaveBeenCalled();
  });

  it('survives the StrictMode mount, unmount, mount', async () => {
    open().close();
    const sheet = open();
    await settled();
    expect(w.entries).toHaveLength(2);
    expect(w.history.go).not.toHaveBeenCalled();
    expect(sheet.onDismiss).not.toHaveBeenCalled();
  });

  it('reuses the entry when one sheet replaces another', async () => {
    const first = open();
    await settled();
    first.close();
    const second = open();
    await settled();
    expect(w.entries).toHaveLength(2);
    expect(w.history.go).not.toHaveBeenCalled();
    back();
    await settled();
    expect(second.onDismiss).toHaveBeenCalledTimes(1);
  });
});

describe('stacked sheets', () => {
  it('Back closes one layer at a time', async () => {
    const outer = open();
    await settled();
    const inner = open();
    await settled();
    expect(w.at()).toBe(2);
    back();
    await settled();
    expect(inner.onDismiss).toHaveBeenCalledTimes(1);
    expect(outer.onDismiss).not.toHaveBeenCalled();
    back();
    await settled();
    expect(outer.onDismiss).toHaveBeenCalledTimes(1);
    expect(w.at()).toBe(0);
  });

  it('closing the inner one leaves the outer open', async () => {
    const outer = open();
    await settled();
    const inner = open();
    await settled();
    inner.close();
    await settled();
    expect([w.at(), w.depth()]).toEqual([1, 1]);
    expect(outer.onDismiss).not.toHaveBeenCalled();
  });

  it.each(['inner first', 'outer first'])('closing both together goes back once (%s)', async (order) => {
    const sheets = [open()];
    await settled();
    sheets.push(open());
    await settled();
    (order === 'inner first' ? sheets.reverse() : sheets).forEach((s) => s.close());
    await settled();
    expect(w.history.go.mock.calls).toEqual([[-2]]);
    expect(w.at()).toBe(0);
    sheets.forEach((s) => expect(s.onDismiss).not.toHaveBeenCalled());
  });

  it('a second close while the first is still going back does not leave the app', async () => {
    const outer = open();
    await settled();
    const inner = open();
    await settled();
    inner.close();
    await Promise.resolve();
    outer.close();
    await settled();
    expect(w.history.go.mock.calls).toEqual([[-1], [-1]]);
    expect(w.at()).toBe(0);
  });

  it('a sheet opened while another is going back stays open with its own entry', async () => {
    open().close();
    const first = open();
    await settled();
    first.close();
    await Promise.resolve();
    const second = open();
    await settled();
    expect(second.onDismiss).not.toHaveBeenCalled();
    expect([w.at(), w.depth()]).toEqual([1, 1]);
  });
});

describe('afterClose', () => {
  it('runs once, after the entry is gone, so a URL change sticks', async () => {
    const sheet = open();
    await settled();
    const fn = vi.fn(() => w.history.replaceState(null, '', '/?m=2026-09'));
    stack.afterClose(fn);
    sheet.close();
    expect(fn).not.toHaveBeenCalled();
    await settled();
    expect([w.at(), w.url()]).toEqual([0, '/?m=2026-09']);
    open().close();
    await settled();
    expect(fn).toHaveBeenCalledTimes(1);
  });

  it('runs once when several sheets close together', async () => {
    const outer = open();
    await settled();
    const inner = open();
    await settled();
    const fn = vi.fn(() => expect(w.at()).toBe(0));
    stack.afterClose(fn);
    inner.close();
    outer.close();
    await settled();
    expect(fn).toHaveBeenCalledTimes(1);
  });

  it('runs when Back did the closing', async () => {
    const fn = vi.fn();
    const sheet = open();
    await settled();
    stack.afterClose(fn);
    back();
    await settled();
    expect(sheet.onDismiss).toHaveBeenCalledTimes(1);
    expect(fn).toHaveBeenCalledTimes(1);
  });
});

describe('stale entries', () => {
  it('Forward into a closed sheet steps back out', async () => {
    const sheet = open();
    await settled();
    sheet.close();
    await settled();
    w.history.go(1);
    await settled();
    expect(w.at()).toBe(0);
  });

  it('a reload on a sheet entry starts again at depth 0', async () => {
    w = fakeWindow([{ state: { sheets: 1 }, url: '/' }]);
    stack = createSheetStack(w.win);
    const sheet = open();
    await settled();
    expect([w.at(), w.depth()]).toEqual([1, 1]);
    sheet.close();
    await settled();
    expect(w.at()).toBe(0);
  });
});

describe('shared page state', () => {
  it('dismisses only the top sheet on Escape, and reports none open once all close together', async () => {
    const count = vi.fn();
    w = fakeWindow();
    stack = createSheetStack(w.win, count);
    const receipt = open();
    const form = open();
    await settled();
    stack.dismissTop();
    await settled();
    expect(form.onDismiss).toHaveBeenCalledTimes(1);
    expect(receipt.onDismiss).not.toHaveBeenCalled();
    expect(count).toHaveBeenLastCalledWith(1);

    const again = open();
    await settled();
    receipt.close();
    again.close();
    expect(count).toHaveBeenLastCalledWith(0);
  });
});
