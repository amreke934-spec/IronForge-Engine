import { memo, useMemo } from 'react';
import { History, LayoutGrid, SlidersHorizontal } from 'lucide-react';
import { motion } from 'motion/react';
import { useLocale } from '../i18n/LocaleContext';

export type DashboardTab = 'home' | 'history' | 'settings';

interface FloatingBottomNavProps {
  activeTab: DashboardTab;
  onSelectTab: (tab: DashboardTab) => void;
}

export const FloatingBottomNav = memo(function FloatingBottomNav({
  activeTab,
  onSelectTab,
}: FloatingBottomNavProps) {
  const { t } = useLocale();

  const navItems = useMemo<
    ReadonlyArray<{
      id: DashboardTab;
      label: string;
      Icon: typeof LayoutGrid;
    }>
  >(
    () => [
      { id: 'home', label: t.navHome, Icon: LayoutGrid },
      { id: 'history', label: t.navHistory, Icon: History },
      { id: 'settings', label: t.navSettings, Icon: SlidersHorizontal },
    ],
    [t.navHistory, t.navHome, t.navSettings]
  );

  return (
    <nav
      aria-label="Primary sections"
      className="pointer-events-none absolute inset-x-0 bottom-3 z-20 px-4 sm:bottom-6"
    >
      <div className="pointer-events-auto grid grid-cols-3 gap-1.5 rounded-[22px] border border-white/12 bg-[#12161F]/95 p-1.5 shadow-[0_12px_32px_rgba(0,0,0,0.65)] backdrop-blur-md">
        {navItems.map(({ id, label, Icon }) => {
          const isActive = id === activeTab;
          return (
            <button
              key={id}
              type="button"
              onClick={() => onSelectTab(id)}
              aria-current={isActive ? 'page' : undefined}
              className="relative flex h-[50px] cursor-pointer flex-col items-center justify-center gap-0.5 rounded-[16px] transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
            >
              {isActive && (
                <motion.span
                  layoutId="floating-nav-active"
                  transition={{ duration: 0.18, ease: [0.16, 1, 0.3, 1] }}
                  className="absolute inset-0 rounded-[16px] border border-white/12 bg-[#181D28]"
                  aria-hidden="true"
                />
              )}
              <Icon
                className={`relative z-10 h-[18px] w-[18px] transition-colors duration-150 ${
                  isActive ? 'text-[#E88642]' : 'text-[#7D899C]'
                }`}
                aria-hidden="true"
              />
              <span
                className={`relative z-10 whitespace-nowrap text-[11.5px] leading-none transition-colors duration-150 ${
                  isActive
                    ? 'font-semibold text-[#F4F6F9]'
                    : 'font-medium text-[#7D899C]'
                }`}
              >
                {label}
              </span>
            </button>
          );
        })}
      </div>
    </nav>
  );
});
