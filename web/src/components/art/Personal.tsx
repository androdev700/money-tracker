import { Art, CREAM, Line, Solid, type ArtProps } from './parts';

const TICKET = 'M-41-25H41Q47-25 47-19V-10.5Q47-8 44.5-7.5A8 8 0 0 0 44.5 7.5Q47 8 47 10.5V19Q47 25 41 25H-41Q-47 25-47 19V10.5Q-47 8-44.5 7.5A8 8 0 0 0-44.5-7.5Q-47-8-47-10.5V-19Q-47-25-41-25Z';

export function Personal(p: ArtProps) {
  return (
    <Art {...p} at={[[11, 21, 7], [104, 100, 5.5]]} ground={[60, 108, 40]}>
      <g transform="translate(64 48) rotate(16)">
        <Solid d={TICKET} fill="#7c6be0" side="#4a3aa6" />
        <Line d="M-36-15H20" color="#afa3f7" w={4} />
      </g>
      <g transform="translate(58 70) rotate(-14)">
        <Solid d={TICKET} fill="#ff9838" side="#c25a17" />
        <path d="M-12-17-6.8-6.2 5-4.6-3.5 3.6-1.5 15.3-12 9.7-22.5 15.3-20.5 3.6-29 -4.6-17.2-6.2Z" fill={CREAM} stroke={CREAM} strokeWidth="3" strokeLinejoin="round" />
        <path d="M22-19V20" stroke={CREAM} strokeWidth="3.5" strokeLinecap="round" strokeDasharray="4 7" />
        <Line d="M33-8V8" color="#c25a17" w={4.5} />
        <Line d="M-38-17H-24" color="#ffc58a" w={4} />
      </g>
    </Art>
  );
}
