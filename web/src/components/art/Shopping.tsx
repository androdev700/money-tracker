import { Art, CREAM, Line, Solid, type ArtProps } from './parts';

export function Shopping(p: ArtProps) {
  return (
    <Art {...p} at={[[16, 24, 8], [107, 18, 5.5]]} ground={[62, 108, 44]}>
      <g transform="rotate(8 82 66)">
        <Line d="M68 38C68 14 92 14 92 38" color="#b06d14" w={5} />
        <Solid d="M56 34H99Q102 34 102.2 37L106 96Q106 101 101 101H56Z" fill="#ffc54d" side="#c98320" dx={3} dy={3} />
        <Line d="M97 44 99 70" color="#ffe3a0" w={4} />
      </g>
      <g transform="rotate(-6 44 74)">
        <Line d="M31 54C31 26 61 26 61 54" color="#b8326f" w={5} />
        <Solid d="M19 50H72Q75 50 75.5 53L80 99Q80 105 74 105H17Q11 105 11 99L15.5 53Q16 50 19 50Z" fill="#f2588f" side="#a82660" />
        <path d="M19 50H72Q75 50 75.5 53L76 58H15L15.5 53Q16 50 19 50Z" fill="#ff8ab2" />
        <Line d="M33 54V62C33 80 59 80 59 62V54" color={CREAM} w={5} />
        <Line d="M21.5 68 19.5 92" color="#ffa3c3" w={4.5} />
      </g>
    </Art>
  );
}
