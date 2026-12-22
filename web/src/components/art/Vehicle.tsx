import { Art, CREAM, Line, NAVY, Solid, type ArtProps } from './parts';

function Wheel({ x, y }: { x: number; y: number }) {
  return (
    <>
      <circle cx={x} cy={y} r="13" fill="#2d466c" />
      <circle cx={x - 0.5} cy={y - 0.5} r="6" fill={CREAM} />
      <circle cx={x - 0.5} cy={y - 0.5} r="2.2" fill={NAVY} />
    </>
  );
}

export function Vehicle(p: ArtProps) {
  return (
    <Art {...p} at={[[17, 30, 8], [104, 26, 5.5]]} ground={[60, 104, 48]}>
      <g transform="rotate(-5 60 70)">
        <Solid d="M24 62C27 40 39 27 58 27S90 40 95 62Z" fill="#5a3fc0" side="#3b2791" dx={3} dy={2} />
        <path d="M34 58C36 45 43 37 54 36V58Z" fill="#e3efff" />
        <path d="M61 36C73 37 81 45 84 58H61Z" fill="#e3efff" />
        <Line d="M41 54 48 43M69 54 74 47" color="#fff" w={3.5} />
        <Solid d="M8 78C8 64 17 57 32 57H88C104 57 111 65 111 77V84Q111 91 104 91H15Q8 91 8 84Z" fill="#8b6cf0" side="#4a31a8" dx={2} dy={4} />
        <path d="M8 80H111V84Q111 91 104 91H15Q8 91 8 84Z" fill={CREAM} />
        <Line d="M19 67C22 64 27 63 33 63H50" color="#bda9ff" w={4} />
        <Line d="M66 70H74" color={CREAM} w={3.5} />
        <ellipse cx="104" cy="71" rx="5" ry="6" fill="#ffd45e" />
        <path d="M8 76V70Q12 68 14 72T12 78H8Z" fill="#ff6f5b" />
        <path d="M16 91C16 78 23 72 32 72S48 78 48 91Z" fill="#4a31a8" />
        <path d="M72 91C72 78 79 72 88 72S104 78 104 91Z" fill="#4a31a8" />
        <Wheel x={32} y={91} />
        <Wheel x={88} y={91} />
      </g>
    </Art>
  );
}
