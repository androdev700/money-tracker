import { Art, CREAM, Line, Solid, type ArtProps } from './parts';

export function Uncategorised(p: ArtProps) {
  return (
    <Art {...p} at={[[18, 40, 7.5], [106, 74, 5.5]]} ground={[60, 109, 34]}>
      <g transform="rotate(10 60 66)">
        <Line d="M60 32C56 14 76 4 82 14S70 30 61 32" color="#c98a3c" w={4} />
        <Solid d="M54 19H66Q70 19 73 22L87 37Q90 40 90 44V97Q90 105 82 105H38Q30 105 30 97V44Q30 40 33 37L47 22Q50 19 54 19Z" fill="#7d9bb0" side="#48637a" />
        <circle cx="60" cy="33" r="7.5" fill={CREAM} />
        <circle cx="60" cy="33" r="3.5" fill="#48637a" />
        <Line d="M60 33C57 24 60 16 66 12" color="#e5a955" w={4} />
        <Line d="M48 60C48 45 72 45 72 60 72 69 60 68 60 78" color={CREAM} w={7.5} />
        <circle cx="60" cy="91" r="4.8" fill={CREAM} />
        <Line d="M37 48V80" color="#b4cad8" w={4} />
      </g>
    </Art>
  );
}
