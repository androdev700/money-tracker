import { Art, CREAM, CREAM_SHADE, Line, Solid, type ArtProps } from './parts';

export function Drinks(p: ArtProps) {
  return (
    <Art {...p} at={[[104, 28, 8], [11, 74, 5.5]]} ground={[58, 108, 40]}>
      <g transform="rotate(5 54 66)">
        <path d="M78 54H88Q102 54 102 68V74Q102 88 88 88H78" stroke="#a8691c" strokeWidth="9" transform="translate(1 4)" />
        <path d="M78 54H88Q102 54 102 68V74Q102 88 88 88H78" stroke={CREAM} strokeWidth="9" />
        <Solid d="M22 36H80L77 98Q76.5 105 70 105H32Q25.5 105 25 98Z" fill="#ffb22e" side="#b8691a" />
        <path d="M24.5 90H77.5L77 98Q76.5 105 70 105H32Q25.5 105 25 98Z" fill="#ffe2a3" />
        <Line d="M34 56 35.5 84" color="#ffdc8a" w={6} />
        <Line d="M51 60V84M67 60 66 84" color="#e88f1a" w={5} />
        <path d="M19 52C10 50 8 36 18 32 18 20 33 14 41 21 48 11 65 13 68 23 80 20 90 31 84 41 85 50 77 54 71 50V58Q71 64 65.5 64T60 58V52C52 57 44 56 40 51 33 56 24 57 19 52Z" fill={CREAM_SHADE} transform="translate(2 3)" />
        <path d="M19 52C10 50 8 36 18 32 18 20 33 14 41 21 48 11 65 13 68 23 80 20 90 31 84 41 85 50 77 54 71 50V58Q71 64 65.5 64T60 58V52C52 57 44 56 40 51 33 56 24 57 19 52Z" fill="#fff9ec" />
        <Line d="M46 30C50 25 57 25 60 29M26 38C27 34 30 32 33 32" color={CREAM_SHADE} w={3} />
      </g>
    </Art>
  );
}
