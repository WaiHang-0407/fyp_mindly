import { createClient } from "npm:@supabase/supabase-js";

interface NotificationRecord {
  id: string;
  user_id: string;
  type: string;
  title: string;
  body: string;
  data?: Record<string, unknown>;
}

interface ServiceAccount {
  client_email: string;
  private_key: string;
  project_id: string;
  token_uri?: string;
}

const encoder = new TextEncoder();

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const payload = await req.json();
    const record = payload?.record as NotificationRecord | undefined;
    if (!record?.user_id) {
      return jsonResponse({ error: "Missing notification record" }, 400);
    }

    const serviceAccount = JSON.parse(
      requiredEnv("FCM_SERVICE_ACCOUNT_JSON"),
    ) as ServiceAccount;

    const supabase = createClient(
      requiredEnv("SUPABASE_URL"),
      requiredEnv("SUPABASE_SERVICE_ROLE_KEY"),
    );

    const { data: tokens, error } = await supabase
      .from("device_tokens")
      .select("token")
      .eq("user_id", record.user_id);

    if (error) {
      console.error("device_tokens lookup failed", error);
      return jsonResponse({ error: "Unable to look up device tokens" }, 500);
    }

    if (!tokens || tokens.length === 0) {
      return jsonResponse({ sent: 0, reason: "no device tokens" });
    }

    const accessToken = await getFcmAccessToken(serviceAccount);

    let sent = 0;
    const staleTokens: string[] = [];

    for (const row of tokens) {
      const result = await sendFcmMessage({
        accessToken,
        projectId: serviceAccount.project_id,
        token: row.token as string,
        title: record.title,
        body: record.body,
        data: record.data ?? {},
      });

      if (result === "stale") {
        staleTokens.push(row.token as string);
      } else if (result) {
        sent++;
      }
    }

    if (staleTokens.length > 0) {
      await supabase.from("device_tokens").delete().in("token", staleTokens);
    }

    return jsonResponse({ sent, stale_removed: staleTokens.length });
  } catch (error) {
    console.error("send-push-notification error", error);
    return jsonResponse({ error: "Unexpected server error" }, 500);
  }
});

async function getFcmAccessToken(
  serviceAccount: ServiceAccount,
): Promise<string> {
  const tokenUri = serviceAccount.token_uri ??
    "https://oauth2.googleapis.com/token";
  const now = Math.floor(Date.now() / 1000);

  const header = { alg: "RS256", typ: "JWT" };
  const claims = {
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: tokenUri,
    iat: now,
    exp: now + 3600,
  };

  const unsignedJwt = `${base64url(JSON.stringify(header))}.${
    base64url(JSON.stringify(claims))
  }`;
  const signature = await signRs256(unsignedJwt, serviceAccount.private_key);
  const jwt = `${unsignedJwt}.${signature}`;

  const response = await fetch(tokenUri, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });

  const data = await response.json();
  if (!response.ok || !data.access_token) {
    throw new Error(`Unable to get FCM access token: ${JSON.stringify(data)}`);
  }

  return data.access_token as string;
}

async function sendFcmMessage(options: {
  accessToken: string;
  projectId: string;
  token: string;
  title: string;
  body: string;
  data: Record<string, unknown>;
}): Promise<boolean | "stale"> {
  const stringData: Record<string, string> = {};
  for (const [key, value] of Object.entries(options.data)) {
    stringData[key] = typeof value === "string"
      ? value
      : JSON.stringify(value);
  }

  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${options.projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${options.accessToken}`,
      },
      body: JSON.stringify({
        message: {
          token: options.token,
          notification: { title: options.title, body: options.body },
          data: stringData,
        },
      }),
    },
  );

  if (response.ok) return true;

  const errorBody = await response.json().catch(() => null);
  const errorStatus = errorBody?.error?.status;
  if (
    errorStatus === "UNREGISTERED" || errorStatus === "NOT_FOUND" ||
    errorStatus === "INVALID_ARGUMENT"
  ) {
    return "stale";
  }

  console.error("FCM send failed", response.status, JSON.stringify(errorBody));
  return false;
}

function base64url(input: string): string {
  return btoa(input)
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");
}

async function signRs256(input: string, pem: string): Promise<string> {
  const key = await importPrivateKey(pem);
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    encoder.encode(input),
  );
  return base64urlFromBuffer(signature);
}

async function importPrivateKey(pem: string): Promise<CryptoKey> {
  const pemContents = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");
  const binaryDer = Uint8Array.from(
    atob(pemContents),
    (c) => c.charCodeAt(0),
  );

  return await crypto.subtle.importKey(
    "pkcs8",
    binaryDer.buffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
}

function base64urlFromBuffer(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary)
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");
}

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing ${name}`);
  return value;
}

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}
