import { memo } from 'react';

interface ForgeLogoProps {
  size?: number;
}

export const ForgeLogo = memo(function ForgeLogo({ size = 76 }: ForgeLogoProps) {
  const radius = Math.round(size * 0.28);

  return (
    <div
      style={{ width: size, height: size, borderRadius: radius }}
      className="relative flex shrink-0 items-center justify-center border border-white/14 bg-[#12161F] shadow-[0_12px_28px_rgba(0,0,0,0.45),0_0_32px_-8px_rgba(232,134,66,0.22)]"
      aria-hidden="true"
    >
      <svg
        width={size}
        height={size}
        viewBox="0 0 100 100"
        fill="none"
        xmlns="http://www.w3.org/2000/svg"
      >
        {/* Outer architectural hexagon frame */}
        <path
          d="M50 20L76 35V65L50 80L24 65V35L50 20Z"
          stroke="#F4F6F9"
          strokeWidth="6.5"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
        {/* Command chevron inside the forged frame */}
        <path
          d="M38 42L48 50L38 58"
          stroke="#F4F6F9"
          strokeWidth="6.5"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
        {/* Forged terminal strike bar */}
        <rect x="52" y="54" width="14" height="5.5" rx="2.75" fill="#E88642" />
      </svg>
    </div>
  );
});
