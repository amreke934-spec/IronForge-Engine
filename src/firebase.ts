import { initializeApp } from 'firebase/app';
import { GithubAuthProvider, GoogleAuthProvider, getAuth } from 'firebase/auth';
import { doc, getDoc, getFirestore, initializeFirestore } from 'firebase/firestore/lite';
import { getStorage } from 'firebase/storage';
import firebaseConfig from '../firebase-applet-config.json';

const app = initializeApp(firebaseConfig);

function encodeUtf8ToBase64(text: string): string {
  const bytes = new TextEncoder().encode(text);
  const chunkSize = 0x8000;
  let binary = '';
  for (let i = 0; i < bytes.length; i += chunkSize) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunkSize));
  }
  return btoa(binary);
}

function installFirestoreProxyFetchTransport(): void {
  if (typeof window === 'undefined' || !window.location?.origin || !window.fetch) {
    return;
  }
  const win = window as Window & { __forgeFirestoreFetchPatched?: boolean };
  if (win.__forgeFirestoreFetchPatched) {
    return;
  }
  win.__forgeFirestoreFetchPatched = true;

  const originalFetch = window.fetch.bind(window);
  const databaseId = firebaseConfig.firestoreDatabaseId || '(default)';
  const allowedPrefixes = [
    `${window.location.origin}/v1/projects/${encodeURIComponent(firebaseConfig.projectId)}/databases/${encodeURIComponent(databaseId)}/`,
    `${window.location.origin}/v1/projects/${firebaseConfig.projectId}/databases/${databaseId}/`,
  ];

  const patchedFetch = async (
    input: RequestInfo | URL,
    init?: RequestInit
  ): Promise<Response> => {
    const rawUrl =
      typeof input === 'string'
        ? input
        : input instanceof URL
          ? input.toString()
          : input.url;

    const matchesFirestoreProxy = allowedPrefixes.some((prefix) =>
      rawUrl.startsWith(prefix)
    );
    if (!matchesFirestoreProxy) {
      return originalFetch(input, init);
    }

    const headerMap: Record<string, string> = {};
    const rawHeaders = init?.headers;
    if (rawHeaders instanceof Headers) {
      rawHeaders.forEach((value, key) => {
        headerMap[key] = value;
      });
    } else if (Array.isArray(rawHeaders)) {
      for (const [key, value] of rawHeaders) {
        headerMap[key] = value;
      }
    } else if (rawHeaders && typeof rawHeaders === 'object') {
      for (const [key, value] of Object.entries(rawHeaders)) {
        if (typeof value === 'string') {
          headerMap[key] = value;
        }
      }
    }

    let bodyText = '';
    if (typeof init?.body === 'string') {
      bodyText = init.body;
    } else if (init?.body instanceof Uint8Array) {
      bodyText = new TextDecoder().decode(init.body);
    } else if (init?.body instanceof ArrayBuffer) {
      bodyText = new TextDecoder().decode(new Uint8Array(init.body));
    }

    const envelope = {
      path: rawUrl.slice(window.location.origin.length),
      method: (init?.method ?? 'POST').toUpperCase(),
      headers: headerMap,
      body: bodyText,
    };

    return originalFetch(`${window.location.origin}/api/firestore`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        data: encodeUtf8ToBase64(JSON.stringify(envelope)),
      }),
      signal: init?.signal,
      credentials: init?.credentials,
    });
  };

  try {
    const descriptor = Object.getOwnPropertyDescriptor(window, 'fetch');
    if (descriptor && descriptor.configurable === false && !descriptor.writable && !descriptor.set) {
      // Fall back to direct same-origin /v1/projects Express proxy when window.fetch is locked.
      return;
    }
    Object.defineProperty(window, 'fetch', {
      configurable: true,
      writable: true,
      value: patchedFetch,
    });
  } catch {
    // Fall back gracefully to direct same-origin /v1/projects Express proxy.
  }
}

installFirestoreProxyFetchTransport();

// CRITICAL: Pass firestoreDatabaseId from firebase-applet-config.json.
// Route Firestore Lite REST calls via same-origin Express proxy (/api/firestore)
// so clients whose network blocks direct firestore.googleapis.com access stay connected.
export const db =
  typeof window !== 'undefined' && window.location?.host
    ? initializeFirestore(
        app,
        {
          host: window.location.host,
          ssl: window.location.protocol === 'https:',
        },
        firebaseConfig.firestoreDatabaseId
      )
    : getFirestore(app, firebaseConfig.firestoreDatabaseId);
export const auth = getAuth(app);
export const storage = getStorage(app);

export const githubProvider = new GithubAuthProvider();
githubProvider.addScope('read:user');
githubProvider.addScope('user:email');
githubProvider.addScope('repo');
githubProvider.addScope('workflow');

export const googleProvider = new GoogleAuthProvider();

export enum OperationType {
  CREATE = 'create',
  UPDATE = 'update',
  DELETE = 'delete',
  LIST = 'list',
  GET = 'get',
  WRITE = 'write',
}

export interface FirestoreErrorInfo {
  error: string;
  operationType: OperationType;
  path: string | null;
  authInfo: {
    userId?: string | null;
    email?: string | null;
    emailVerified?: boolean | null;
    isAnonymous?: boolean | null;
    tenantId?: string | null;
    providerInfo?: {
      providerId?: string | null;
      email?: string | null;
    }[];
  };
}

export function handleFirestoreError(
  error: unknown,
  operationType: OperationType,
  path: string | null
): never {
  const errInfo: FirestoreErrorInfo = {
    error: error instanceof Error ? error.message : String(error),
    authInfo: {
      userId: auth.currentUser?.uid,
      email: auth.currentUser?.email,
      emailVerified: auth.currentUser?.emailVerified,
      isAnonymous: auth.currentUser?.isAnonymous,
      tenantId: auth.currentUser?.tenantId,
      providerInfo:
        auth.currentUser?.providerData?.map((provider) => ({
          providerId: provider.providerId,
          email: provider.email,
        })) ?? [],
    },
    operationType,
    path,
  };
  console.error('Firestore Error: ', JSON.stringify(errInfo));
  throw new Error(JSON.stringify(errInfo));
}

async function testConnection(): Promise<void> {
  try {
    await getDoc(doc(db, 'test', 'connection'));
  } catch (error) {
    const code =
      typeof error === 'object' && error !== null && 'code' in error
        ? String((error as { code?: unknown }).code)
        : '';
    if (
      code === 'unavailable' ||
      (error instanceof Error && error.message.includes('the client is offline'))
    ) {
      console.error('Please check your Firebase configuration.');
    }
  }
}

void testConnection();
