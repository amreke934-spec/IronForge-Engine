import {
  lazy,
  Suspense,
  useCallback,
  useEffect,
  useRef,
  useState,
} from 'react';
import { AnimatePresence, motion, MotionConfig } from 'motion/react';
import { ErrorBoundary } from './components/ErrorBoundary';
import { MobileLoginScreen } from './components/MobileLoginScreen';
import { FirebaseProvider, useFirebaseAuth } from './contexts/FirebaseContext';
import { LocaleProvider, useLocale } from './i18n/LocaleContext';
import { ensureFirebaseUserWorkspace } from './services/firebaseWorkspace';

const LazyDashboardScreen = lazy(() =>
  import('./components/DashboardScreen').then((module) => ({
    default: module.DashboardScreen,
  }))
);

function DashboardLoadingFrame() {
  return (
    <div className="flex h-full w-full flex-col bg-[#0A0D12] p-5">
      <div className="h-12 w-full animate-pulse rounded-xl bg-[#12161F]" />
      <div className="mt-6 flex justify-center gap-5">
        <div className="h-[138px] w-[138px] animate-pulse rounded-full bg-[#12161F]" />
        <div className="h-[138px] w-[138px] animate-pulse rounded-full bg-[#12161F]" />
      </div>
      <div className="mt-8 space-y-3">
        <div className="h-28 w-full animate-pulse rounded-[16px] bg-[#12161F]" />
        <div className="h-28 w-full animate-pulse rounded-[16px] bg-[#12161F]" />
      </div>
    </div>
  );
}

function ForgeCommandShell() {
  const { user: firebaseUser, isAuthReady, signOutFirebase } = useFirebaseAuth();
  const { locale } = useLocale();
  const [accountDeleted, setAccountDeleted] = useState(false);
  const bootstrappedUidRef = useRef<string | null>(null);
  const localeRef = useRef(locale);
  localeRef.current = locale;

  const isAuthenticated = Boolean(firebaseUser);

  useEffect(() => {
    if (!isAuthReady) return;
    if (!firebaseUser) {
      bootstrappedUidRef.current = null;
      return;
    }
    if (bootstrappedUidRef.current === firebaseUser.uid) return;
    bootstrappedUidRef.current = firebaseUser.uid;
    setAccountDeleted(false);
    void ensureFirebaseUserWorkspace(firebaseUser, localeRef.current).catch(
      (error) => {
        console.error('Failed to bootstrap Firebase workspace:', error);
      }
    );
  }, [isAuthReady, firebaseUser]);

  const handleSignOut = useCallback(() => {
    if (firebaseUser) {
      void signOutFirebase();
    }
  }, [firebaseUser, signOutFirebase]);

  const handleAccountDeleted = useCallback(() => {
    bootstrappedUidRef.current = null;
    setAccountDeleted(true);
  }, []);

  const handleDismissDeletedBanner = useCallback(() => {
    setAccountDeleted(false);
  }, []);

  return (
    <div className="relative flex h-[100dvh] w-full items-center justify-center overflow-hidden bg-[#06080B] sm:p-6">
      {/* Subtle studio ambient depth on desktop frame */}
      <div
        className="pointer-events-none fixed inset-0 hidden sm:block"
        style={{
          background:
            'radial-gradient(circle at 50% 45%, rgba(232, 134, 66, 0.06) 0%, rgba(6, 8, 11, 0) 58%)',
        }}
        aria-hidden="true"
      />

      {/* Full-bleed on mobile viewports, adaptive mobile/foldable frame on desktop */}
      <div className="relative h-full w-full overflow-hidden sm:h-[min(844px,calc(100dvh-48px))] sm:w-[390px] sm:rounded-[44px] sm:border sm:border-white/14 sm:bg-[#0A0D12] sm:shadow-[0_32px_80px_rgba(0,0,0,0.85),0_0_0_1px_rgba(255,255,255,0.04)]">
        <AnimatePresence mode="wait">
          {isAuthenticated ? (
            <motion.div
              key="dashboard"
              initial={{ opacity: 0, x: 12 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: -12 }}
              transition={{ duration: 0.16, ease: [0.16, 1, 0.3, 1] }}
              className="h-full w-full"
            >
              <Suspense fallback={<DashboardLoadingFrame />}>
                <LazyDashboardScreen
                  onSignOut={handleSignOut}
                  onAccountDeleted={handleAccountDeleted}
                />
              </Suspense>
            </motion.div>
          ) : (
            <motion.div
              key="login"
              initial={{ opacity: 0, x: -12 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: 12 }}
              transition={{ duration: 0.16, ease: [0.16, 1, 0.3, 1] }}
              className="h-full w-full"
            >
              <MobileLoginScreen
                accountDeleted={accountDeleted}
                onDismissDeletedBanner={handleDismissDeletedBanner}
              />
            </motion.div>
          )}
        </AnimatePresence>
      </div>
    </div>
  );
}

export default function App() {
  return (
    <ErrorBoundary>
      <MotionConfig reducedMotion="user">
        <FirebaseProvider>
          <LocaleProvider>
            <ForgeCommandShell />
          </LocaleProvider>
        </FirebaseProvider>
      </MotionConfig>
    </ErrorBoundary>
  );
}
