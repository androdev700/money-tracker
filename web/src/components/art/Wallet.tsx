import { Art, CREAM, Line, NAVY, Solid, type ArtProps } from './parts';

/** The hero on Home: wider than the category art, at 160 by 140. */
export function Wallet(p: ArtProps) {
  return (
    <Art {...p} viewBox="0 0 160 140" at={[[20, 40, 10], [148, 34, 7]]} ground={[84, 128, 62]}>
      <g transform="rotate(-6 84 80)">
        <path d="M26 66V56Q26 45 37 45H129Q141 45 141 57V70Z" fill="#8c3719" />
        <g transform="rotate(14 96 50)">
          <Solid d="M56 14H124Q131 14 131 21V70H49V21Q49 14 56 14Z" fill="#5b9bf3" side="#2a5fb0" dx={3} dy={2} />
          <path d="M49 27H131V38H49Z" fill={NAVY} />
        </g>
        <g transform="rotate(-5 80 50)">
          <Solid d="M46 26H112Q119 26 119 33V80H39V33Q39 26 46 26Z" fill={CREAM} side="#dcb987" dx={3} dy={2} />
          <rect x="48" y="35" width="15" height="11" rx="3" fill="#ffb63d" />
          <Line d="M90 38H108" color="#dcb987" w={4} />
        </g>
        <Solid d="M36 52H130Q142 52 142 64V112Q142 124 130 124H36Q24 124 24 112V64Q24 52 36 52Z" fill="#d9693b" side="#8c3719" dx={5} dy={5} />
        <path d="M36 60H128Q134 60 134 66V110Q134 116 128 116H38Q32 116 32 110V66Q32 60 38 60Z" stroke="#f7a97e" strokeWidth="2" strokeLinecap="round" strokeDasharray="5 5" />
        <Solid d="M116 76H142Q149 76 149 83V95Q149 102 142 102H116Q103 102 103 89T116 76Z" fill="#f08a55" side="#8c3719" dx={2} dy={4} />
        <circle cx="118" cy="90.5" r="5.5" fill="#8c3719" />
        <circle cx="117" cy="89" r="5.5" fill={CREAM} />
      </g>
      <g transform="translate(36 102) rotate(-12)">
        <circle r="25" fill="#b8691a" cx="4" cy="3" />
        <circle r="25" fill="#ffc94d" />
        <circle r="19.5" stroke="#eda32f" strokeWidth="2.5" />
        <path d="M-9-12H10M-9-4.5H10M-9-12H-4C6-12 6 3-4 3H-8L5 14" stroke="#8f4a10" strokeWidth="4" strokeLinejoin="round" />
        <Line d="M-20-7C-18-13-14-17-9-19.5" color="#fff0b8" w={3} />
      </g>
    </Art>
  );
}
