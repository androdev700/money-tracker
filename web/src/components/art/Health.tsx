import { Art, CREAM, CREAM_SHADE, Line, Solid, type ArtProps } from './parts';

export function Health(p: ArtProps) {
  return (
    <Art {...p} at={[[104, 34, 8], [98, 62, 5]]} ground={[62, 108, 42]}>
      <g transform="rotate(-6 50 62)">
        <Solid d="M30 34H72Q82 38 82 49V95Q82 104 73 104H29Q20 104 20 95V49Q20 38 30 34Z" fill="#25a3b5" side="#0e6473" />
        <path d="M20 56H82V88H20Z" fill={CREAM} />
        <path d="M82 56 86 60V92L82 88Z" fill={CREAM_SHADE} />
        <Line d="M51 63V81M42 72H60" color="#f2604f" w={7.5} />
        <Line d="M28 50C28 46 30 43 33 41.5M28 95V96" color="#8be0e6" w={4.5} />
        <Solid d="M27 12H75Q80 12 80 17V31Q80 36 75 36H27Q22 36 22 31V17Q22 12 27 12Z" fill="#fff9ec" side={CREAM_SHADE} dx={3} dy={3} />
        <Line d="M33 20V28M42 20V28M51 20V28M60 20V28M69 20V28" color={CREAM_SHADE} w={3.5} />
      </g>
      <g transform="rotate(-24 88 94)">
        <rect x="67" y="87" width="42" height="20" rx="10" fill="#a93733" />
        <rect x="66" y="84" width="42" height="20" rx="10" fill="#fff9ec" />
        <path d="M87 84H76A10 10 0 0 0 76 104H87Z" fill="#f2604f" />
        <Line d="M75 90H81" color="#ffab97" w={3.5} />
      </g>
    </Art>
  );
}
