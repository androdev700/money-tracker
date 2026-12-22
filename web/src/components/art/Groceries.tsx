import { Art, CREAM, Line, Solid, type ArtProps } from './parts';

export function Groceries(p: ArtProps) {
  return (
    <Art {...p} at={[[13, 30, 7.5], [109, 26, 5.5]]} ground={[61, 109, 40]}>
      <Line d="M25 56C25 4 95 4 95 56" color="#1c6b45" w={6} />
      <g transform="rotate(20 84 40)">
        <Solid d="M74 22Q74 11 83 11T92 22V66H74Z" fill="#f0a04b" side="#b9692a" dx={3} dy={1} />
        <Line d="M79 25 86 21M79 36 86 32M79 47 86 43" color="#ffd79a" w={3.5} />
      </g>
      <path d="M20 58C12 49 18 39 26 39 26 29 38 24 45 31 54 28 60 38 56 45L54 62H22Z" fill="#57b66a" />
      <path d="M38 62C36 52 37 44 41 36M37 50 29 45M38 53 47 46" stroke="#a5e09a" strokeWidth="3" strokeLinecap="round" />
      <circle cx="65" cy="49" r="16" fill="#c43a35" />
      <circle cx="63" cy="48" r="15" fill="#f2604f" />
      <Line d="M54 45C55 41 58 39 61 38.5" color="#ffab97" w={3.5} />
      <Line d="M64 34C64 30 66 27 69 26" color="#1c6b45" w={3.5} />
      <Solid d="M18 60H98L91 98Q90 104 84 104H32Q26 104 25 98Z" fill="#3aa56c" side="#1c6b45" />
      <Line d="M26 74 28.5 90" color="#7fd3a0" w={4} />
      <Line d="M39 74 41 92M52 74 52 92M65 74 64 92M80 74 78 92" color="#1c6b45" w={5.5} />
      <Solid d="M17 55H99Q104 55 104 60T99 66H17Q12 66 12 60.5T17 55Z" fill={CREAM} side="#17573a" dx={2} dy={3.5} />
    </Art>
  );
}
