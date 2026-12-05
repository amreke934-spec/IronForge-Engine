import { useEffect, useState } from 'react';
import { GithubAuthProvider, signInWithPopup } from 'firebase/auth';
import { Loader2 } from 'lucide-react';
import { motion } from 'motion/react';
import { useFirebaseAuth } from '../contexts/FirebaseContext';
import { auth, githubProvider } from '../firebase';
import { useLocale } from '../i18n/LocaleContext';
import { BottomSheet } from './BottomSheet';
import { ForgeLogo } from './ForgeLogo';

type LegalDoc = 'terms' | 'privacy' | null;

interface MobileLoginScreenProps {
  accountDeleted?: boolean;
  onDismissDeletedBanner?: () => void;
}

const prefetchDashboard = () => {
  void import('./DashboardScreen');
};

export function MobileLoginScreen({
  accountDeleted = false,
  onDismissDeletedBanner,
}: MobileLoginScreenProps) {
  const { setGithubAccessToken } = useFirebaseAuth();
  const { t, isRtl } = useLocale();
  const [isAuthorizingGithub, setIsAuthorizingGithub] = useState(false);
  const [authError, setAuthError] = useState<string | null>(null);
  const [activeLegalDoc, setActiveLegalDoc] = useState<LegalDoc>(null);

  useEffect(() => {
    if (!accountDeleted || !onDismissDeletedBanner) return;
    const dismissTimer = window.setTimeout(() => {
      onDismissDeletedBanner();
    }, 4500);
    return () => window.clearTimeout(dismissTimer);
  }, [accountDeleted, onDismissDeletedBanner]);

  const handleGitHubSignIn = async () => {
    if (isAuthorizingGithub) return;
    setIsAuthorizingGithub(true);
    setAuthError(null);
    prefetchDashboard();
    try {
      const result = await signInWithPopup(auth, githubProvider);
      const credential = GithubAuthProvider.credentialFromResult(result);
      setGithubAccessToken(credential?.accessToken ?? null);
    } catch (error) {
      const code =
        typeof error === 'object' && error !== null && 'code' in error
          ? String((error as { code?: unknown }).code)
          : '';
      if (code === 'auth/operation-not-allowed') {
        setAuthError(t.githubProviderDisabledError);
      } else if (code === 'auth/popup-blocked') {
        setAuthError(t.popupBlockedError);
      } else if (
        code !== 'auth/popup-closed-by-user' &&
        code !== 'auth/cancelled-popup-request'
      ) {
        setAuthError(t.firebaseSyncError);
      }
    } finally {
      setIsAuthorizingGithub(false);
    }
  };

  return (
    <div
      dir={isRtl ? 'rtl' : 'ltr'}
      className="relative flex h-full w-full flex-col overflow-hidden bg-[#0A0D12] text-[#F4F6F9]"
    >
      {accountDeleted && (
        <div
          role="status"
          className="absolute inset-x-5 top-4 z-30 rounded-[14px] border border-white/14 bg-[#181D28] px-4 py-3 text-center text-[13px] font-medium text-[#F4F6F9] shadow-lg sm:top-12"
        >
          {t.accountDeletedMessage}
        </div>
      )}

      {authError && (
        <div
          role="alert"
          className="absolute inset-x-5 top-4 z-30 rounded-[14px] border border-[#F87171]/35 bg-[#181D28] px-4 py-3 text-center text-[13px] font-medium text-[#F87171] shadow-lg sm:top-12"
        >
          {authError}
        </div>
      )}

      {/* Subtle radial depth behind center brand lockup */}
      <div
        className="pointer-events-none absolute inset-0"
        style={{
          background:
            'radial-gradient(circle at 50% 38%, rgba(232, 134, 66, 0.09) 0%, rgba(10, 13, 18, 0) 64%)',
        }}
        aria-hidden="true"
      />

      {/* Simulated mobile safe-area status bar on desktop preview frame */}
      <div
        dir="ltr"
        className="relative z-10 hidden h-11 shrink-0 items-center justify-between px-7 pt-2 text-[13px] font-semibold tracking-tight text-[#F4F6F9]/90 sm:flex"
        aria-hidden="true"
      >
        <span className="tabular-nums">9:41</span>
        <div className="flex items-center gap-1.5">
          <svg width="16" height="11" viewBox="0 0 16 11" fill="currentColor">
            <rect x="0" y="7" width="2.5" height="4" rx="0.8" />
            <rect x="4.2" y="5" width="2.5" height="6" rx="0.8" />
            <rect x="8.4" y="2.8" width="2.5" height="8.2" rx="0.8" />
            <rect x="12.6" y="0.5" width="2.5" height="10.5" rx="0.8" />
          </svg>
          <svg width="23" height="11" viewBox="0 0 23 11" fill="none">
            <rect x="0.5" y="0.5" width="19" height="10" rx="2.6" stroke="currentColor" strokeOpacity="0.45" />
            <rect x="2" y="2" width="16" height="7" rx="1.4" fill="currentColor" />
            <path d="M21 3.75V7.25C21.8 6.9 22.25 6.25 22.25 5.5C22.25 4.75 21.8 4.1 21 3.75Z" fill="currentColor" fillOpacity="0.45" />
          </svg>
        </div>
      </div>

      {/* Main single-screen non-scrolling layout */}
      <main className="relative z-10 flex flex-1 flex-col px-7 pb-4 pt-6 sm:pt-4">
        <motion.div
          initial={{ opacity: 0, y: 8 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.16, ease: [0.16, 1, 0.3, 1] }}
          className="flex flex-1 flex-col items-center"
        >
          <div className="flex-[3]" />

          {/* Centered Brand Lockup */}
          <div className="flex flex-col items-center text-center">
            <ForgeLogo size={76} />
            <h1 className="mt-6 font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[28px] font-bold leading-[1.2] tracking-[-0.02em] text-[#F4F6F9]">
              {t.appTitle}
            </h1>
            <p className="mt-2.5 max-w-[280px] text-balance text-[15px] leading-[1.55] text-[#94A0B2]">
              {t.loginTagline}
            </p>
          </div>

          <div className="flex-[4]" />

          {/* Lower Thumb-Zone: Single Prominent GitHub CTA & Legal Links */}
          <div className="flex w-full flex-col items-center">
            <button
              type="button"
              onMouseEnter={prefetchDashboard}
              onFocus={prefetchDashboard}
              onClick={() => {
                void handleGitHubSignIn();
              }}
              disabled={isAuthorizingGithub}
              className="group relative flex h-[54px] w-full cursor-pointer items-center justify-center gap-3 rounded-[14px] bg-[#F4F6F9] px-5 font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[15.5px] font-semibold tracking-[-0.01em] text-[#0A0D12] shadow-[0_10px_30px_rgba(0,0,0,0.45)] transition-all duration-150 ease-[cubic-bezier(0.16,1,0.3,1)] hover:bg-white active:scale-[0.985] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642] focus-visible:ring-offset-2 focus-visible:ring-offset-[#0A0D12] disabled:cursor-default disabled:opacity-80"
            >
              {isAuthorizingGithub ? (
                <Loader2 className="h-5 w-5 animate-spin text-[#0A0D12]" aria-hidden="true" />
              ) : (
                <svg
                  width="20"
                  height="20"
                  viewBox="0 0 24 24"
                  fill="currentColor"
                  aria-hidden="true"
                  className="shrink-0"
                >
                  <path
                    fillRule="evenodd"
                    clipRule="evenodd"
                    d="M12 1.5C6.2 1.5 1.5 6.2 1.5 12C1.5 16.65 4.5 20.58 8.68 21.97C9.2 22.07 9.4 21.74 9.4 21.46C9.4 21.21 9.39 20.55 9.39 19.67C6.47 20.3 5.85 18.26 5.85 18.26C5.37 17.05 4.68 16.73 4.68 16.73C3.73 16.08 4.75 16.09 4.75 16.09C5.81 16.17 6.37 17.18 6.37 17.18C7.31 18.79 8.84 18.33 9.44 18.06C9.53 17.38 9.81 16.92 10.11 16.66C7.78 16.4 5.33 15.5 5.33 11.49C5.33 10.35 5.74 9.42 6.41 8.69C6.3 8.43 5.94 7.36 6.51 5.92C6.51 5.92 7.39 5.64 9.4 7C10.24 6.77 11.13 6.65 12.02 6.65C12.91 6.65 13.8 6.77 14.64 7C16.65 5.64 17.53 5.92 17.53 5.92C18.1 7.36 17.74 8.43 17.63 8.69C18.3 9.42 18.71 10.35 18.71 11.49C18.71 15.51 16.25 16.39 13.91 16.65C14.29 16.98 14.62 17.62 14.62 18.61C14.62 20.02 14.61 21.16 14.61 21.46C14.61 21.74 14.8 22.08 15.34 21.97C19.51 20.58 22.5 16.65 22.5 12C22.5 6.2 17.8 1.5 12 1.5Z"
                  />
                </svg>
              )}
              <span className="whitespace-nowrap">{t.continueWithGithub}</span>
            </button>

            <footer className="mt-3 flex items-center justify-center gap-1.5">
              <button
                type="button"
                onClick={() => setActiveLegalDoc('terms')}
                className="min-h-[44px] cursor-pointer whitespace-nowrap rounded-lg px-2 text-[13px] font-medium text-[#7D899C] transition-colors duration-150 hover:text-[#F4F6F9] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
              >
                {t.termsOfService}
              </button>
              <span className="text-[13px] text-[#7D899C]/60" aria-hidden="true">
                ·
              </span>
              <button
                type="button"
                onClick={() => setActiveLegalDoc('privacy')}
                className="min-h-[44px] cursor-pointer whitespace-nowrap rounded-lg px-2 text-[13px] font-medium text-[#7D899C] transition-colors duration-150 hover:text-[#F4F6F9] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
              >
                {t.privacyPolicy}
              </button>
            </footer>
          </div>
        </motion.div>
      </main>

      {/* Bottom home indicator on desktop preview frame */}
      <div className="relative z-10 hidden h-5 shrink-0 items-center justify-center sm:flex" aria-hidden="true">
        <div className="h-[4px] w-32 rounded-full bg-white/20" />
      </div>

      {/* Interactive Terms & Privacy Modal Sheet */}
      <BottomSheet
        isOpen={activeLegalDoc !== null}
        onClose={() => setActiveLegalDoc(null)}
        title={activeLegalDoc === 'terms' ? t.termsOfService : t.privacyPolicy}
      >
        <h2 className="font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[20px] font-bold text-[#F4F6F9]">
          {activeLegalDoc === 'terms' ? t.termsOfService : t.privacyPolicy}
        </h2>
        <p className="mt-3 text-[14.5px] leading-[1.65] text-[#94A0B2]">
          {activeLegalDoc === 'terms' ? t.termsSummary : t.privacySummary}
        </p>
        <button
          type="button"
          onClick={() => setActiveLegalDoc(null)}
          className="mt-6 flex h-[48px] w-full cursor-pointer items-center justify-center rounded-[12px] border border-white/14 font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[14px] font-semibold text-[#F4F6F9] transition-colors duration-150 hover:bg-white/5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
        >
          {t.close}
        </button>
      </BottomSheet>
    </div>
  );
}
