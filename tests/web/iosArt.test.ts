import { mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { type ComponentType, createElement } from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it } from 'vitest';
import { ART, Wallet } from '../../web/src/components/art/index.ts';
import type { ArtProps } from '../../web/src/components/art/parts.tsx';

const ART_DIR = fileURLToPath(new URL('../../ios/MoneyTracker/Assets.xcassets/Art', import.meta.url));
const INFO = { author: 'xcode', version: 1 };

type Scheme = 'light' | 'dark';

const LIGHT_DARK_FILL = /^fill:light-dark\(rgb\(255 255 255 \/ ([\d.]+)\), rgb\(255 255 255 \/ ([\d.]+)\)\)$/;

/** Xcode draws only plain SVG attributes, so anything CSS has to be resolved here. */
function standalone(markup: string, scheme: Scheme): string {
  return `${markup
    .replace(/<svg viewBox="0 0 (\d+) (\d+)"/, '<svg xmlns="http://www.w3.org/2000/svg" width="$1" height="$2" viewBox="0 0 $1 $2"')
    .replace(' aria-hidden="true"', '')
    .replace(/ fill="#fff" style="([^"]*)"/g, (_, style: string) => {
      const glow = LIGHT_DARK_FILL.exec(style);
      if (!glow) throw new Error(`Can't turn this style into SVG attributes: ${style}`);
      return ` fill="#fff" fill-opacity="${glow[scheme === 'light' ? 1 : 2]}"`;
    })
    .replace(/><\/(?!g>|svg>)\w+>/g, '/>')
    .replaceAll('><', '>\n<')}\n`;
}

/** Spaced like Xcode's own files, so opening the catalogue there changes nothing. */
const contents = (value: object) => `${JSON.stringify(value, null, 2).replaceAll('": ', '" : ')}\n`;

function imageset(name: string, Drawing: ComponentType<ArtProps>, sparkles: boolean): [path: string, text: string][] {
  const markup = renderToStaticMarkup(createElement(Drawing, { sparkles }));
  const light = standalone(markup, 'light');
  const dark = standalone(markup, 'dark');
  const files: [string, string][] = [[`${name}.svg`, light]];
  const images: object[] = [{ filename: `${name}.svg`, idiom: 'universal' }];
  if (dark !== light) {
    files.push([`${name}-dark.svg`, dark]);
    images.push({ appearances: [{ appearance: 'luminosity', value: 'dark' }], filename: `${name}-dark.svg`, idiom: 'universal' });
  }
  const properties = { 'preserves-vector-representation': true, 'template-rendering-intent': 'original' };
  files.push(['Contents.json', contents({ images, info: INFO, properties })]);
  return files.map(([file, text]) => [`${name}.imageset/${file}`, text]);
}

/** `food` is `Art/Food` in a tile, and `Art/FoodSparkles` where the web passes `sparkles`. */
function expectedFiles(): Map<string, string> {
  const drawings = [...Object.entries(ART), ['wallet', Wallet] as const];
  return new Map([
    ['Contents.json', contents({ info: INFO, properties: { 'provides-namespace': true } })],
    ...drawings.flatMap(([id, Drawing]) => {
      const name = id[0].toUpperCase() + id.slice(1);
      return [...imageset(name, Drawing, false), ...imageset(`${name}Sparkles`, Drawing, true)];
    }),
  ]);
}

function committedFiles(): string[] {
  return readdirSync(ART_DIR, { recursive: true, withFileTypes: true })
    .filter((f) => f.isFile() && f.name !== '.DS_Store')
    .map((f) => join(f.parentPath, f.name).slice(ART_DIR.length + 1));
}

describe('iPhone drawings', () => {
  const expected = expectedFiles();

  if (process.env.UPDATE_IOS_ART) {
    rmSync(ART_DIR, { recursive: true, force: true });
    for (const [path, text] of expected) {
      mkdirSync(dirname(join(ART_DIR, path)), { recursive: true });
      writeFileSync(join(ART_DIR, path), text);
    }
  }

  it('use only attributes Xcode can draw', () => {
    for (const [path, text] of expected) {
      if (path.endsWith('.svg')) expect(text, path).not.toMatch(/style=|class=|aria-|\bid=|var\(|light-dark|currentColor|rgb\(|NaN|undefined/);
    }
  });

  it('match the web drawings (if not, run UPDATE_IOS_ART=1 npx vitest run tests/web/iosArt.test.ts)', () => {
    expect(committedFiles().sort()).toEqual([...expected.keys()].sort());
    for (const [path, text] of expected) expect(readFileSync(join(ART_DIR, path), 'utf8'), path).toBe(text);
  });
});
