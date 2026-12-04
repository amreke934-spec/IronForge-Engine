import { memo } from 'react';
import type { TechStack } from '../data/mockRepositories';

interface StackSelectorProps {
  selectedStack: TechStack;
  onChange: (stack: TechStack) => void;
}

function FlutterEmblem() {
  return (
    <svg
      width="50"
      height="50"
      viewBox="0 0 24 24"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      aria-hidden="true"
    >
      {/* Upper diagonal beam */}
      <path d="M14.31 2L4 12.31L7.19 15.5L20.69 2H14.31Z" fill="#54C5F8" />
      {/* Crisp white-blue highlight along top edge */}
      <path d="M14.31 2H15.4L5.1 12.31H4L14.31 2Z" fill="#E6F7FF" />
      {/* Lower chevron wing */}
      <path d="M14.31 11.55L8.79 17.08L11.98 20.27L20.69 11.55H14.31Z" fill="#54C5F8" />
      {/* Lower junction diamond */}
      <path d="M11.98 20.27L14.31 22.6H20.69L15.17 17.08L11.98 20.27Z" fill="#29B6F6" />
      {/* Deep blue shadow triangle */}
      <path d="M8.79 17.08L11.98 20.27L15.17 17.08L11.98 13.89L8.79 17.08Z" fill="#01579B" />
    </svg>
  );
}

function AndroidRobotEmblem({ active }: { active: boolean }) {
  const eyeFill = active ? '#121E19' : '#10141C';
  return (
    <svg
      width="50"
      height="50"
      viewBox="0 0 24 24"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      aria-hidden="true"
    >
      {/* Antennae */}
      <path
        d="M7.2 4.6L8.9 7.6M16.8 4.6L15.1 7.6"
        stroke="#3DDC84"
        strokeWidth="1.6"
        strokeLinecap="round"
      />
      {/* Head dome */}
      <path
        d="M4 15.2C4 10.7817 7.58172 7.2 12 7.2C16.4183 7.2 20 10.7817 20 15.2H4Z"
        fill="#3DDC84"
      />
      {/* Eyes */}
      <circle cx="8.7" cy="11.7" r="1.05" fill={eyeFill} />
      <circle cx="15.3" cy="11.7" r="1.05" fill={eyeFill} />
      {/* Body shoulders */}
      <path
        d="M4 17.1C4 16.6582 4.35817 16.3 4.8 16.3H19.2C19.6418 16.3 20 16.6582 20 17.1V18.4C20 19.7255 18.9255 20.8 17.6 20.8H6.4C5.07452 20.8 4 19.7255 4 18.4V17.1Z"
        fill="#3DDC84"
      />
    </svg>
  );
}

export const StackSelector = memo(function StackSelector({
  selectedStack,
  onChange,
}: StackSelectorProps) {
  const isFlutter = selectedStack === 'flutter';
  const isKotlin = selectedStack === 'kotlin';

  return (
    <div
      dir="ltr"
      role="radiogroup"
      aria-label="Target technology stack"
      className="flex items-center justify-center gap-5 py-1"
    >
      {/* Left Circular Card: Flutter */}
      <button
        type="button"
        role="radio"
        aria-checked={isFlutter}
        onClick={() => onChange('flutter')}
        className={`flex h-[138px] w-[138px] shrink-0 cursor-pointer flex-col items-center justify-center rounded-full transition-all duration-200 ease-[cubic-bezier(0.16,1,0.3,1)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#38BDF8] focus-visible:ring-offset-2 focus-visible:ring-offset-[#0A0D12] sm:h-[144px] sm:w-[144px] ${
          isFlutter
            ? 'scale-100 border-2 border-[#38BDF8]/85 bg-[#141C27] opacity-100 shadow-[0_0_28px_-6px_rgba(56,189,248,0.45),inset_0_1px_0_rgba(255,255,255,0.12)]'
            : 'scale-[0.96] border border-white/10 bg-[#10141C] opacity-55 hover:border-white/22 hover:opacity-85'
        }`}
      >
        <FlutterEmblem />
        <span
          className={`mt-2.5 font-['Plus_Jakarta_Sans',sans-serif] text-[15px] tracking-[-0.015em] ${
            isFlutter ? 'font-bold text-[#F4F6F9]' : 'font-semibold text-[#94A0B2]'
          }`}
        >
          Flutter
        </span>
      </button>

      {/* Right Circular Card: Kotlin */}
      <button
        type="button"
        role="radio"
        aria-checked={isKotlin}
        onClick={() => onChange('kotlin')}
        className={`flex h-[138px] w-[138px] shrink-0 cursor-pointer flex-col items-center justify-center rounded-full transition-all duration-200 ease-[cubic-bezier(0.16,1,0.3,1)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#3DDC84] focus-visible:ring-offset-2 focus-visible:ring-offset-[#0A0D12] sm:h-[144px] sm:w-[144px] ${
          isKotlin
            ? 'scale-100 border-2 border-[#3DDC84]/85 bg-[#121E19] opacity-100 shadow-[0_0_28px_-6px_rgba(61,220,132,0.42),inset_0_1px_0_rgba(255,255,255,0.12)]'
            : 'scale-[0.96] border border-white/10 bg-[#10141C] opacity-55 hover:border-white/22 hover:opacity-85'
        }`}
      >
        <AndroidRobotEmblem active={isKotlin} />
        <span
          className={`mt-2.5 font-['Plus_Jakarta_Sans',sans-serif] text-[15px] tracking-[-0.015em] ${
            isKotlin ? 'font-bold text-[#F4F6F9]' : 'font-semibold text-[#94A0B2]'
          }`}
        >
          Kotlin
        </span>
      </button>
    </div>
  );
});
