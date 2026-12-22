import { Art, CREAM, Line, NAVY, Solid, type ArtProps } from './parts';

export function Fuel(p: ArtProps) {
  return (
    <Art {...p} at={[[12, 32, 7.5], [88, 14, 6]]} ground={[58, 108, 44]}>
      <path d="M76 66H80Q87 66 87 73V84Q87 92 95 92T103 84V56" stroke="#4a6796" strokeWidth="6" strokeLinecap="round" strokeLinejoin="round" />
      <Line d="M96 38 82 33M92 46V52L99 55" color="#4a6796" w={5.5} />
      <Solid d="M95 28H102Q109 28 109 35V57Q109 61 105 61H101Q97 61 97 57V47H93Q89 47 89 43V34Q89 28 95 28Z" fill="#ffc24a" side="#c27a1c" dx={2} dy={2} />
      <Line d="M95 34H101" color="#ffe5a6" w={3.5} />
      <Solid d="M32 12H66Q75 12 75 21V102H23V21Q23 12 32 12Z" fill="#f2564f" side="#a92b36" dx={5} dy={0} />
      <rect x="31" y="21" width="36" height="25" rx="5" fill={NAVY} />
      <path d="M36 21H62Q67 21 67 26V28L46 46H36Q31 46 31 41V26Q31 21 36 21Z" fill="#d9ecff" opacity=".92" />
      <Line d="M38 30H50M38 37H45" color="#6f9fd0" w={3.5} />
      <path d="M50 56C58 66 63 72 63 79A13.5 13.5 0 0 1 36 79C36 72 42 66 50 56Z" fill={CREAM} />
      <Line d="M43 79C43 83 45 85 48 86" color="#ffb63d" w={3.5} />
      <Line d="M29.5 54V88" color="#ff9b8e" w={4} />
      <Solid d="M20 98H79Q83 98 83 102T79 106H20Q16 106 16 102T20 98Z" fill="#34507a" side={NAVY} dx={2} dy={3} />
    </Art>
  );
}
