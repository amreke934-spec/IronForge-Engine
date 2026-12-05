import express, { type Request, type Response } from 'express';
import fs from 'node:fs';
import path from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';

interface FirebaseAppletConfig {
  projectId?: string;
  firestoreDatabaseId?: string;
}

const currentFilePath = fileURLToPath(import.meta.url);
const rootDir = path.dirname(currentFilePath);

function loadFirebaseConfig(): FirebaseAppletConfig {
  const candidates = [
    path.resolve(rootDir, 'firebase-applet-config.json'),
    path.resolve(process.cwd(), 'firebase-applet-config.json'),
  ];
  for (const candidate of candidates) {
    if (fs.existsSync(candidate)) {
      const raw = fs.readFileSync(candidate, 'utf8');
      return JSON.parse(raw) as FirebaseAppletConfig;
    }
  }
  throw new Error('Missing firebase-applet-config.json');
}

const firebaseConfig = loadFirebaseConfig();
const projectId = firebaseConfig.projectId?.trim() ?? '';
const databaseId = firebaseConfig.firestoreDatabaseId?.trim() || '(default)';

if (!projectId) {
  throw new Error('Missing projectId in firebase-applet-config.json');
}

const allowedFirestorePrefix = `/v1/projects/${encodeURIComponent(projectId)}/databases/${encodeURIComponent(databaseId)}/`;
const allowedFirestoreRawPrefix = `/v1/projects/${projectId}/databases/${databaseId}/`;

const ALLOWED_FORWARD_HEADERS = [
  'authorization',
  'content-type',
  'accept',
  'x-goog-api-client',
  'x-goog-request-params',
  'google-cloud-resource-prefix',
  'x-firebase-appcheck',
  'x-firebase-gmpid',
  'x-goog-iam-authorization-token',
  'x-goog-api-key',
] as const;

const ALLOWED_RESPONSE_HEADERS = [
  'content-type',
  'cache-control',
  'x-debug-tracking-id',
] as const;

function isAllowedFirestorePath(pathname: string): boolean {
  if (pathname.includes('..') || pathname.includes('//')) {
    return false;
  }
  return (
    pathname.startsWith(allowedFirestorePrefix) ||
    pathname.startsWith(allowedFirestoreRawPrefix)
  );
}

function isJsonContentType(contentType: string | null): boolean {
  if (!contentType) return false;
  const normalized = contentType.toLowerCase();
  return normalized.includes('application/json') || normalized.includes('+json');
}

function isHtmlPayload(payload: Buffer): boolean {
  const sample = payload.subarray(0, 64).toString('utf8').trimStart().toLowerCase();
  return sample.startsWith('<html') || sample.startsWith('<!doctype');
}

async function sleep(ms: number): Promise<void> {
  await new Promise((resolve) => setTimeout(resolve, ms));
}

async function forwardToFirestore(params: {
  rawPathAndQuery: string;
  method: string;
  incomingHeaders: Record<string, string | string[] | undefined>;
  bodyBytes?: Uint8Array<ArrayBuffer>;
  res: Response;
}): Promise<void> {
  const { rawPathAndQuery, method, incomingHeaders, bodyBytes, res } = params;

  if (method === 'OPTIONS') {
    res.status(204).end();
    return;
  }

  let parsedUrl: URL;
  try {
    parsedUrl = new URL(rawPathAndQuery, 'https://firestore.googleapis.com');
  } catch {
    res.status(400).json({ error: { code: 400, message: 'Invalid request URL' } });
    return;
  }

  if (!isAllowedFirestorePath(parsedUrl.pathname)) {
    res.status(403).json({ error: { code: 403, message: 'Forbidden Firestore target' } });
    return;
  }

  const upstreamUrl = `https://firestore.googleapis.com${parsedUrl.pathname}${parsedUrl.search}`;
  const headers = new Headers();
  for (const headerName of ALLOWED_FORWARD_HEADERS) {
    const value = incomingHeaders[headerName];
    if (typeof value === 'string' && value.length > 0) {
      headers.set(headerName, value);
    }
  }

  const hasBody =
    method !== 'GET' &&
    method !== 'HEAD' &&
    bodyBytes !== undefined &&
    bodyBytes.byteLength > 0;

  const maxAttempts = 3;
  let lastMessage = 'Upstream Firestore proxy failed';

  for (let attempt = 0; attempt < maxAttempts; attempt++) {
    try {
      const upstreamResponse = await fetch(upstreamUrl, {
        method,
        headers,
        body: hasBody ? bodyBytes : undefined,
        signal: AbortSignal.timeout(25_000),
      });

      const payload = Buffer.from(await upstreamResponse.arrayBuffer());
      const contentType = upstreamResponse.headers.get('content-type');
      const looksHtml =
        isHtmlPayload(payload) ||
        (Boolean(contentType) && !isJsonContentType(contentType));
      const isTransientStatus =
        upstreamResponse.status === 502 ||
        upstreamResponse.status === 503 ||
        upstreamResponse.status === 504;

      if ((looksHtml || isTransientStatus) && attempt < maxAttempts - 1) {
        lastMessage = `Upstream Firestore returned ${upstreamResponse.status}`;
        await sleep(350 * (attempt + 1));
        continue;
      }

      if (looksHtml) {
        res.status(503).json({
          error: {
            code: 503,
            status: 'UNAVAILABLE',
            message: `Firestore upstream returned non-JSON response (${upstreamResponse.status})`,
          },
        });
        return;
      }

      res.status(upstreamResponse.status);
      for (const headerName of ALLOWED_RESPONSE_HEADERS) {
        const value = upstreamResponse.headers.get(headerName);
        if (value) {
          res.setHeader(headerName, value);
        }
      }
      if (!contentType) {
        res.setHeader('content-type', 'application/json; charset=utf-8');
      }
      res.send(payload);
      return;
    } catch (error) {
      lastMessage =
        error instanceof Error ? error.message : 'Upstream Firestore proxy failed';
      if (attempt < maxAttempts - 1) {
        await sleep(350 * (attempt + 1));
        continue;
      }
    }
  }

  res.status(503).json({
    error: {
      code: 503,
      status: 'UNAVAILABLE',
      message: lastMessage,
    },
  });
}

const ALLOWED_RPC_METHODS = new Set(['GET', 'POST', 'PUT', 'PATCH', 'DELETE']);

async function startServer(): Promise<void> {
  const app = express();
  app.disable('x-powered-by');

  app.get('/api/health', (_req: Request, res: Response) => {
    res.json({ ok: true });
  });

  app.post(
    '/api/firestore',
    express.json({ limit: '2mb' }),
    async (req: Request, res: Response) => {
      const encoded =
        typeof req.body === 'object' &&
        req.body !== null &&
        typeof (req.body as { data?: unknown }).data === 'string'
          ? (req.body as { data: string }).data
          : '';

      if (!encoded) {
        res.status(400).json({
          error: { code: 400, status: 'INVALID_ARGUMENT', message: 'Missing Firestore envelope' },
        });
        return;
      }

      let envelope: {
        path?: unknown;
        method?: unknown;
        headers?: unknown;
        body?: unknown;
      };
      try {
        const decodedJson = Buffer.from(encoded, 'base64').toString('utf8');
        envelope = JSON.parse(decodedJson) as {
          path?: unknown;
          method?: unknown;
          headers?: unknown;
          body?: unknown;
        };
      } catch {
        res.status(400).json({
          error: { code: 400, status: 'INVALID_ARGUMENT', message: 'Invalid Firestore envelope' },
        });
        return;
      }

      const rawPath = typeof envelope.path === 'string' ? envelope.path : '';
      const method =
        typeof envelope.method === 'string' &&
        ALLOWED_RPC_METHODS.has(envelope.method.toUpperCase())
          ? envelope.method.toUpperCase()
          : 'POST';

      const normalizedHeaders: Record<string, string | undefined> = {};
      if (typeof envelope.headers === 'object' && envelope.headers !== null) {
        for (const [key, value] of Object.entries(
          envelope.headers as Record<string, unknown>
        )) {
          if (typeof value === 'string') {
            normalizedHeaders[key.toLowerCase()] = value;
          }
        }
      }

      const bodyBytes =
        typeof envelope.body === 'string' && envelope.body.length > 0
          ? Uint8Array.from(Buffer.from(envelope.body, 'utf8'))
          : undefined;

      await forwardToFirestore({
        rawPathAndQuery: rawPath,
        method,
        incomingHeaders: normalizedHeaders,
        bodyBytes,
        res,
      });
    }
  );

  app.use(
    '/api/firestore',
    (
      err: unknown,
      _req: Request,
      res: Response,
      _next: express.NextFunction
    ) => {
      const message =
        err instanceof Error ? err.message : 'Firestore API request error';
      res.status(400).json({
        error: {
          code: 400,
          status: 'INVALID_ARGUMENT',
          message,
        },
      });
    }
  );

  app.use(
    '/v1/projects',
    express.raw({ type: '*/*', limit: '2mb' }),
    async (req: Request, res: Response) => {
      const bodyBytes = Buffer.isBuffer(req.body)
        ? Uint8Array.from(req.body as Buffer)
        : undefined;
      await forwardToFirestore({
        rawPathAndQuery: req.originalUrl,
        method: req.method,
        incomingHeaders: req.headers,
        bodyBytes,
        res,
      });
    }
  );

  app.use(
    '/v1/projects',
    (
      err: unknown,
      _req: Request,
      res: Response,
      _next: express.NextFunction
    ) => {
      const message =
        err instanceof Error ? err.message : 'Firestore proxy request error';
      res.status(400).json({
        error: {
          code: 400,
          status: 'INVALID_ARGUMENT',
          message,
        },
      });
    }
  );

  const isProd = process.env.NODE_ENV === 'production';
  if (!isProd) {
    const { createServer: createViteServer } = await import('vite');
    const vite = await createViteServer({
      server: {
        middlewareMode: true,
        allowedHosts: true,
      },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distDir = path.resolve(rootDir, 'dist');
    app.use(express.static(distDir));
    app.get('*', (_req: Request, res: Response) => {
      res.sendFile(path.join(distDir, 'index.html'));
    });
  }

  const port = Number(process.env.PORT) || 3000;
  app.listen(port, '0.0.0.0', () => {
    console.log(`Server listening on http://0.0.0.0:${port}`);
  });
}

void startServer();
