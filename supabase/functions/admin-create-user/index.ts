// Creates a new auth user + role/profile rows on behalf of an admin.
//
// This runs with the service role key, which must never be embedded in the
// Flutter web client, so account creation (which needs
// `auth.admin.createUser`) has to happen here instead of in the app.
import { createClient } from "jsr:@supabase/supabase-js@2";

const ALLOWED_ROLES = ["patient", "listener", "admin"];

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status: number) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json({ error: "Method not allowed." }, 405);
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return json({ error: "Missing authorization header." }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    return json({ error: "Server is not configured correctly." }, 500);
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const jwt = authHeader.replace(/^Bearer\s+/i, "");
  const { data: callerData, error: callerError } = await admin.auth.getUser(
    jwt,
  );
  if (callerError || !callerData.user) {
    return json({ error: "Invalid session." }, 401);
  }

  const { data: callerProfile, error: callerProfileError } = await admin
    .from("users")
    .select("role, is_active")
    .eq("id", callerData.user.id)
    .maybeSingle();

  if (
    callerProfileError || !callerProfile || callerProfile.role !== "admin" ||
    callerProfile.is_active !== true
  ) {
    return json({ error: "Only active admins can create users." }, 403);
  }

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid request body." }, 400);
  }

  const email = String(body.email ?? "").trim();
  const password = String(body.password ?? "");
  const name = String(body.name ?? "").trim();
  const role = String(body.role ?? "").trim();
  const gender = body.gender == null ? null : String(body.gender).trim();
  const phoneNo = body.phoneNo == null ? null : String(body.phoneNo).trim();
  const dob = body.dob == null ? null : String(body.dob).trim();

  if (!email || !password || !name || !role) {
    return json({ error: "email, password, name and role are required." }, 400);
  }
  if (!ALLOWED_ROLES.includes(role)) {
    return json(
      { error: `role must be one of: ${ALLOWED_ROLES.join(", ")}` },
      400,
    );
  }
  if (password.length < 8) {
    return json({ error: "Password must be at least 8 characters." }, 400);
  }

  const { data: created, error: createError } = await admin.auth.admin
    .createUser({
      email,
      password,
      email_confirm: true,
    });

  if (createError || !created.user) {
    return json(
      { error: createError?.message ?? "Unable to create account." },
      400,
    );
  }

  const newUserId = created.user.id;

  const { error: roleError } = await admin
    .from("users")
    .upsert({ id: newUserId, role, is_active: true }, { onConflict: "id" });

  if (roleError) {
    await admin.auth.admin.deleteUser(newUserId);
    return json({ error: `Unable to assign role: ${roleError.message}` }, 400);
  }

  // A plain 'listener' account has no patient access, so it gets a
  // `listener` row instead of a `patients` row — 'patient' and 'admin'
  // accounts get a `patients` row for their contact/profile info.
  // ('patient_listener' is never created here — see ALLOWED_ROLES.)
  const profileError = role === "listener"
    ? (await admin.from("listener").insert({ user_id: newUserId, name }))
      .error
    : (await admin.from("patients").upsert(
      { id: newUserId, name, gender, phoneno: phoneNo, dob },
      { onConflict: "id" },
    )).error;

  if (profileError) {
    await admin.auth.admin.deleteUser(newUserId);
    return json(
      { error: `Unable to save profile: ${profileError.message}` },
      400,
    );
  }

  return json({ id: newUserId }, 200);
});
