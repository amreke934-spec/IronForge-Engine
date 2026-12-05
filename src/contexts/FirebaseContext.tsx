import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import {
  GithubAuthProvider,
  onAuthStateChanged,
  reauthenticateWithPopup,
  signOut,
  type User,
} from 'firebase/auth';
import { auth, githubProvider } from '../firebase';

interface FirebaseContextValue {
  user: User | null;
  isAuthReady: boolean;
  githubAccessToken: string | null;
  setGithubAccessToken: (token: string | null) => void;
  refreshGithubAccessToken: () => Promise<string | null>;
  signOutFirebase: () => Promise<void>;
}

const FirebaseContext = createContext<FirebaseContextValue | null>(null);

export function FirebaseProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [isAuthReady, setIsAuthReady] = useState(false);
  // Strictly held in runtime memory only — never persisted to localStorage, sessionStorage, or Firestore.
  const [githubAccessToken, setGithubAccessToken] = useState<string | null>(null);

  useEffect(() => {
    const unsubscribe = onAuthStateChanged(auth, (nextUser) => {
      setUser(nextUser);
      if (!nextUser) {
        setGithubAccessToken(null);
      }
      setIsAuthReady(true);
    });
    return () => unsubscribe();
  }, []);

  const refreshGithubAccessToken = useCallback(async (): Promise<string | null> => {
    const current = auth.currentUser;
    if (!current) return null;
    const result = await reauthenticateWithPopup(current, githubProvider);
    const credential = GithubAuthProvider.credentialFromResult(result);
    const token = credential?.accessToken ?? null;
    setGithubAccessToken(token);
    return token;
  }, []);

  const signOutFirebase = useCallback(async (): Promise<void> => {
    setGithubAccessToken(null);
    await signOut(auth);
  }, []);

  const value = useMemo<FirebaseContextValue>(
    () => ({
      user,
      isAuthReady,
      githubAccessToken,
      setGithubAccessToken,
      refreshGithubAccessToken,
      signOutFirebase,
    }),
    [
      user,
      isAuthReady,
      githubAccessToken,
      refreshGithubAccessToken,
      signOutFirebase,
    ]
  );

  return (
    <FirebaseContext.Provider value={value}>{children}</FirebaseContext.Provider>
  );
}

export function useFirebaseAuth(): FirebaseContextValue {
  const ctx = useContext(FirebaseContext);
  if (!ctx) {
    throw new Error('useFirebaseAuth must be used inside FirebaseProvider');
  }
  return ctx;
}
