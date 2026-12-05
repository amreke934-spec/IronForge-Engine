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
import { syncGitHubWorkspace } from './services/firebaseWorkspace';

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
  const {
    user: firebaseUser,
    isAuthReady,
    githubAccessToken,
    signOutFirebase,
  } = useFirebaseAuth();
  const { locale } = useLocale();
  const [accountDeleted, setAccountDeleted] = useState(false);
  const lastSyncKeyRef = useRef<string | null>(null);
  const localeRef = useRef(locale);
  localeRef.current = locale;

  const isAuthenticated = Boolean(firebaseUser);

  useEffect(() => {
    if (!isAuthReady) return;
    if (!firebaseUser) {
      lastSyncKeyRef.current = null;
      return;
    }
    const syncKey = `${firebaseUser.uid}:${githubAccessToken ? 'auth' : 'public'}`;
    if (lastSyncKeyRef.current === syncKey) return;
    lastSyncKeyRef.current = syncKey;
    setAccountDeleted(false);

    let cancelled = false;
    let retryTimer: number | undefined;
    let retryCount = 0;

    const runSync = () => {
      void syncGitHubWorkspace(
        firebaseUser,
        localeRef.current,
        githubAccessToken
      ).catch((error) => {
        if (cancelled) return;
        const msg = error instanceof Error ? error.message : String(error);
        const isTransientOffline =
          msg.includes('the client is offline') ||
          msg.includes('unavailable') ||
          msg.includes('deadline-exceeded') ||
          msg.includes('Failed to fetch') ||
          msg.includes('is not valid JSON') ||
          msg.includes('Unexpected token') ||
          msg.includes('network-request-failed');
        if (isTransientOffline) {
          lastSyncKeyRef.current = null;
          if (retryCount < 2) {
            retryCount += 1;
            retryTimer = window.setTimeout(() => {
              if (!cancelled && navigator.onLine) {
                lastSyncKeyRef.current = syncKey;
                runSync();
              }
            }, 3000 * retryCount);
            return;
          }
        }
        console.error('Failed to sync GitHub workspace:', error);
      });
    };

    runSync();

    const handleOnline = () => {
      if (lastSyncKeyRef.current === null && !cancelled) {
        retryCount = 0;
        lastSyncKeyRef.current = syncKey;
        runSync();
      }
    };
    window.addEventListener('online', handleOnline);

    return () => {
      cancelled = true;
      if (retryTimer !== undefined) {
        window.clearTimeout(retryTimer);
      }
      window.removeEventListener('online', handleOnline);
    };
  }, [isAuthReady, firebaseUser, githubAccessToken]);

  const handleSignOut = useCallback(() => {
    if (firebaseUser) {
      void signOutFirebase();
    }
  }, [firebaseUser, signOutFirebase]);

  const handleAccountDeleted = useCallback(() => {
    lastSyncKeyRef.current = null;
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
