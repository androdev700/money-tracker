import { Art, CREAM, CREAM_SHADE, Line, Solid, type ArtProps } from './parts';

export function Home(p: ArtProps) {
  return (
    <Art {...p} at={[[16, 26, 8], [108, 34, 5.5]]} ground={[57, 106, 49]}>
      <Solid d="M78 16H91V46H78Z" fill="#f4a08a" side="#b23c35" dx={3} dy={0} />
      <Solid d="M26 50 58 24 90 50V104H26Z" fill={CREAM} side={CREAM_SHADE} dx={6} dy={0} />
      <path d="M26 50 58 24 90 50V66L58 40 26 66Z" fill={CREAM_SHADE} />
      <Solid d="M52 14.5Q58 10 64 14.5L106 48Q110 52 106.5 56.5T97.5 57.5L58 27 18.5 57.5Q13 61 9.5 56.5T10 48Z" fill="#f0654a" side="#b23c35" dx={3} dy={5} />
      <Line d="M19 49 50 24.5" color="#ff9c84" w={4} />
      <path d="M62 104V78Q62 68 72 68T82 78V104Z" fill="#24599c" />
      <path d="M62 104V79Q62 71 70 71T78 79V104Z" fill="#4a90e2" />
      <circle cx="73.5" cy="89" r="2.2" fill={CREAM} />
      <rect x="34" y="68" width="20" height="20" rx="4" fill="#24599c" />
      <rect x="36.5" y="70.5" width="15" height="15" rx="2" fill="#ffd66b" />
      <path d="M44 70V86M36 78H52" stroke="#24599c" strokeWidth="2.5" />
      <path d="M14 106C7 102 9 92 17 92 18 84 30 84 31 92 40 91 42 102 35 106Z" fill="#2f8a55" />
      <path d="M13 103C9 98 12 93 18 94 19 86 28 86 29 94 35 93 37 99 33 103Z" fill="#5cba74" />
    </Art>
  );
}
