import { Art, CREAM, GLOW, Line, Solid, type ArtProps } from './parts';

export function Food(p: ArtProps) {
  return (
    <Art {...p} at={[[14, 30, 8], [108, 40, 5.5]]} ground={[61, 109, 38]}>
      <g transform="rotate(-5 60 70)">
        <Line d="M66 50 97 9" color="#8a3f1d" w={5} />
        <Line d="M75 52 108 14" color="#b85a2b" w={5} />
        <Solid d="M15 55C16 79 29 96 44 101Q46 106 51 106H67Q72 106 74 101C89 96 102 79 103 55Z" fill="#ff8a3d" side="#c4551f" />
        <ellipse cx="60" cy="55" rx="46" ry="13" fill={CREAM} />
        <ellipse cx="60" cy="55.5" rx="39.5" ry="9.5" fill="#b5501c" />
        <path d="M23 53C22 41 33 33 45 35 52 27 69 28 73 37 80 38 84 45 84 61 70 65.5 47 65.5 34 62.5 28 61 24 58 23 53Z" fill="#ffcf5c" />
        <Line d="M31 52C32 43 43 39 50 45S55 58 48 60" color="#e9a02f" w={3} />
        <Line d="M52 36C62 34 68 42 66 50S60 60 63 61" color="#e9a02f" w={3} />
        <Line d="M41 52C43 49 47 51 46 55" color="#e9a02f" w={3} />
        <path d="M24 53C18 43 24 34 33 32 38 40 36 50 28 56Z" fill="#4fae63" />
        <Line d="M27 51 31 39" color="#8fd48a" w={2.5} />
        <ellipse cx="83" cy="50" rx="14" ry="11" fill={CREAM} transform="rotate(-14 83 50)" />
        <ellipse cx="83.5" cy="50.5" rx="7.5" ry="6" fill="#ff9d2e" transform="rotate(-14 83 50)" />
        <path d="M16.5 65C38 75 82 75 101.5 65 100.5 69 99.3 72 98 75 78 84 40 84 20 75 18.5 72 17.3 69 16.5 65Z" fill={CREAM} />
        <Line d="M28 84C31 89 35 92.5 40 95" color="#ffb47d" w={5} />
      </g>
      <path d="M37.6 27.5C34 20 42 17.5 37.6 11A2.5 2.5 0 0 1 42 8.5C48 17 39.5 20 42.2 25.5A2.5 2.5 0 0 1 37.6 27.5Z" fill="#fff" style={GLOW} />
    </Art>
  );
}
