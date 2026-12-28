// ABLA 360 Attendance QR Edge Function
// QR tokens are generated and encrypted server-side. The database stores only
// a SHA-256 hash plus AES-256-GCM ciphertext; the encryption key stays in
// Supabase Edge Function Secrets and is never returned to the browser.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { corsHeaders, isAllowedOrigin } from "../_shared/cors.ts";

type Payload = {
  action?: string;
  student_id?: string;
  reason?: string;
};

function reply(req: Request, status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders(req), "Content-Type": "application/json" },
  });
}

function toHex(bytes: Uint8Array): string {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

function fromHex(hex: string): Uint8Array {
  if (!/^(?:[0-9a-f]{2})+$/i.test(hex)) {
    throw new Error("Invalid hexadecimal data.");
  }
  const bytes = new Uint8Array(hex.length / 2);
  for (let i = 0; i < bytes.length; i++) {
    bytes[i] = Number.parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  }
  return bytes;
}

function fromPgBytea(value: unknown): Uint8Array {
  if (typeof value !== "string") throw new Error("Invalid database binary value.");
  const hex = value.startsWith("\\x") ? value.slice(2) : value;
  return fromHex(hex);
}

function toPgBytea(bytes: Uint8Array): string {
  return `\\x${toHex(bytes)}`;
}

function readQrEncryptionSecret(): string | undefined {
  const exact = Deno.env.get("QR_TOKEN_ENCRYPTION_KEY");
  if (exact) return exact;

  // Some hosted runtimes may expose an environment key with surrounding
  // whitespace. Match by trimmed name without logging or returning its value.
  const environment = Deno.env.toObject();
  const matchingName = Object.keys(environment).find(
    (name) => name.trim() === "QR_TOKEN_ENCRYPTION_KEY",
  );
  return matchingName ? environment[matchingName] : undefined;
}

function getEncryptionKey(): Uint8Array {
  const encoded = readQrEncryptionSecret();
  if (!encoded) throw new Error("QR encryption key is not configured.");
  let binary: string;
  try {
    binary = atob(encoded);
  } catch {
    throw new Error("QR encryption key is not valid base64.");
  }
  const key = Uint8Array.from(binary, (char) => char.charCodeAt(0));
  if (key.length !== 32) throw new Error("QR encryption key must decode to 32 bytes.");
  return key;
}

function toArrayBuffer(bytes: Uint8Array): ArrayBuffer {
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  return copy.buffer;
}

async function importAesKey(raw: Uint8Array): Promise<CryptoKey> {
  return await crypto.subtle.importKey("raw", toArrayBuffer(raw), { name: "AES-GCM" }, false, ["encrypt", "decrypt"]);
}

async function sha256(bytes: Uint8Array): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest("SHA-256", toArrayBuffer(bytes)));
}

async function createCredentialData(studentId: string, key: CryptoKey) {
  const randomToken = crypto.getRandomValues(new Uint8Array(32));
  const token = toHex(randomToken);
  const tokenHash = await sha256(new TextEncoder().encode(token));
  const nonce = crypto.getRandomValues(new Uint8Array(12));
  const aad = new TextEncoder().encode(`${studentId}:${toHex(tokenHash)}`);
  const encrypted = new Uint8Array(await crypto.subtle.encrypt(
    { name: "AES-GCM", iv: toArrayBuffer(nonce), additionalData: toArrayBuffer(aad), tagLength: 128 },
    key,
    toArrayBuffer(new TextEncoder().encode(token)),
  ));
  return { token, tokenHash, nonce, encrypted };
}

function isUuid(value: unknown): value is string {
  return typeof value === "string" &&
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

Deno.serve(async (req: Request) => {
  if (!isAllowedOrigin(req)) {
    return new Response(JSON.stringify({ error: "Origin not allowed." }), {
      status: 403,
      headers: { ...corsHeaders(req), "Content-Type": "application/json" },
    });
  }
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(req) });
  if (req.method !== "POST") return reply(req, 405, { error: "Method not allowed." });

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return reply(req, 401, { error: "A signed-in staff session is required." });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!supabaseUrl || !anonKey) {
    return reply(req, 503, { error: "Server configuration is incomplete." });
  }

  // Forward the caller's JWT. This function never uses a service-role key.
  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: userData, error: userError } = await supabase.auth.getUser();
  if (userError || !userData.user) {
    return reply(req, 401, { error: "The staff session is invalid or expired." });
  }

  const { data: profile, error: profileError } = await supabase
    .from("staff_profiles")
    .select("id, role, is_active")
    .eq("user_id", userData.user.id)
    .eq("is_active", true)
    .maybeSingle();

  if (profileError || !profile || !["proprietor", "administrator"].includes(profile.role)) {
    return reply(req, 403, { error: "Only active school leadership can manage QR credentials." });
  }

  let payload: Payload;
  try {
    payload = await req.json();
  } catch {
    return reply(req, 400, { error: "A valid JSON request is required." });
  }

  if (payload.action === "health") {
    const configuredKey = readQrEncryptionSecret();
    const matchingEnvironmentNames = Object.keys(Deno.env.toObject())
      .filter((name) => name.toUpperCase().includes("QR_TOKEN_ENCRYPTION_KEY"))
      .map((name) => name.trim());
    let base64Valid = false;
    let decodedBytes = 0;
    if (configuredKey) {
      try {
        decodedBytes = atob(configuredKey).length;
        base64Valid = true;
      } catch {
        base64Valid = false;
      }
    }
    return reply(req, 200, {
      status: "authenticated",
      role: profile.role,
      encryption_key_configured: Boolean(configuredKey),
      encryption_key_character_count: configuredKey?.length ?? 0,
      encryption_key_base64_valid: base64Valid,
      encryption_key_decoded_bytes: decodedBytes,
      matching_environment_names: matchingEnvironmentNames,
    });
  }

  if (!["issue", "replace", "reprint", "bulk_issue", "bulk_reprint", "revoke"].includes(payload.action ?? "")) {
    return reply(req, 400, { error: "Unsupported QR action." });
  }
  const isBulkIssue = payload.action === "bulk_issue";
  const isBulkReprint = payload.action === "bulk_reprint";
  if (!isBulkIssue && !isBulkReprint && !isUuid(payload.student_id)) {
    return reply(req, 400, { error: "A valid student_id is required." });
  }
  if (payload.action === "replace" &&
      (typeof payload.reason !== "string" || payload.reason.trim().length < 1 ||
       payload.reason.trim().length > 250)) {
    return reply(req, 400, { error: "A replacement reason of 1 to 250 characters is required." });
  }
  if (payload.action === "revoke" &&
      (typeof payload.reason !== "string" || payload.reason.trim().length < 3 ||
       payload.reason.trim().length > 250)) {
    return reply(req, 400, { error: "A revocation reason of 3 to 250 characters is required." });
  }

  try {
    if (!isBulkIssue && !isBulkReprint) {
      const { data: targetStudent, error: targetStudentError } = await supabase
        .from("students")
        .select("id, enrolment_status")
        .eq("id", payload.student_id)
        .maybeSingle();

      if (targetStudentError) {
        return reply(req, 400, { error: "Could not verify the pupil's current enrolment status." });
      }
      if (!targetStudent) {
        return reply(req, 404, { error: "The pupil record was not found." });
      }
      if (targetStudent.enrolment_status !== "Active") {
        return reply(req, 409, { error: "QR credentials can only be issued, replaced or reprinted for active pupils." });
      }
    }

    if (payload.action === "revoke") {
      const { data, error } = await supabase.rpc(
        "staff_revoke_student_qr_credential",
        { p_student_id: payload.student_id, p_reason: payload.reason!.trim() },
      );
      if (error) return reply(req, 400, { error: "Could not revoke the pupil's active QR credential." });
      return reply(req, 200, {
        action: "revoke",
        student_id: payload.student_id,
        revoked_count: Number(data ?? 0),
      });
    }

    const rawKey = getEncryptionKey();
    const key = await importAesKey(rawKey);

    if (payload.action === "bulk_issue") {
      const { data: students, error: studentsError, count } = await supabase
        .from("students")
        .select("id, admission_number, full_name, class_name", { count: "exact" })
        .eq("enrolment_status", "Active")
        .order("full_name")
        .range(0, 249);

      if (studentsError) {
        return reply(req, 400, { error: "Could not load the active pupil register for QR issuance." });
      }
      if ((count ?? 0) > 250) {
        return reply(req, 413, {
          error: "The active pupil register exceeds the safe batch limit. Process the register in smaller batches.",
          active_pupil_count: count,
          batch_limit: 250,
        });
      }

      let issued = 0;
      let skipped = 0;
      const failures: Array<{ admission_number: string | null; full_name: string | null; stage: string }> = [];

      for (const student of students ?? []) {
        const { data: existing, error: existingError } = await supabase.rpc(
          "staff_get_student_qr_credential_ciphertext",
          { p_student_id: student.id },
        );

        if (existingError) {
          failures.push({
            admission_number: student.admission_number ?? null,
            full_name: student.full_name ?? null,
            stage: "credential_check",
          });
          continue;
        }
        if (!Array.isArray(existing)) {
          failures.push({
            admission_number: student.admission_number ?? null,
            full_name: student.full_name ?? null,
            stage: "credential_check_result",
          });
          continue;
        }
        if (existing.length === 1) {
          skipped++;
          continue;
        }
        if (existing.length > 1) {
          failures.push({
            admission_number: student.admission_number ?? null,
            full_name: student.full_name ?? null,
            stage: "multiple_active_credentials",
          });
          continue;
        }

        const credential = await createCredentialData(student.id, key);
        const { data: stored, error: storeError } = await supabase.rpc(
          "staff_store_student_qr_credential",
          {
            p_student_id: student.id,
            p_token_hash: toPgBytea(credential.tokenHash),
            p_encrypted_token: toPgBytea(credential.encrypted),
            p_encryption_nonce: toPgBytea(credential.nonce),
          },
        );

        if (storeError || !Array.isArray(stored) || stored.length !== 1) {
          // A concurrent issuer may have won the unique-active-credential race.
          const { data: afterRace, error: afterRaceError } = await supabase.rpc(
            "staff_get_student_qr_credential_ciphertext",
            { p_student_id: student.id },
          );
          if (!afterRaceError && Array.isArray(afterRace) && afterRace.length === 1) {
            skipped++;
          } else {
            failures.push({
              admission_number: student.admission_number ?? null,
              full_name: student.full_name ?? null,
              stage: "credential_storage",
            });
          }
          continue;
        }

        issued++;
      }

      return reply(req, 200, {
        partial_success: failures.length > 0,
        action: "bulk_issue",
        total_active_pupils: count ?? (students?.length ?? 0),
        processed: students?.length ?? 0,
        issued,
        already_had_credentials: skipped,
        failed: failures.length,
        failures,
        note: "QR tokens remain encrypted in the database. No raw QR tokens are returned by bulk issuance.",
      });
    }

    if (payload.action === "bulk_reprint") {
      const { data: students, error: studentsError, count } = await supabase
        .from("students")
        .select("id, admission_number, full_name, class_name", { count: "exact" })
        .eq("enrolment_status", "Active")
        .order("full_name")
        .range(0, 249);

      if (studentsError) {
        return reply(req, 400, { error: "Could not load the active pupil register for QR card printing." });
      }
      if ((count ?? 0) > 250) {
        return reply(req, 413, { error: "The active pupil register exceeds the safe print batch limit.", active_pupil_count: count });
      }

      const cards: Array<{ student_id: string; admission_number: string | null; full_name: string | null; class_name: string | null; qr_token: string }> = [];
      let missing = 0;
      const failures: Array<{ admission_number: string | null; full_name: string | null; stage: string }> = [];

      for (const student of students ?? []) {
        try {
          const { data, error } = await supabase.rpc(
            "staff_get_student_qr_credential_ciphertext",
            { p_student_id: student.id },
          );
          if (error || !Array.isArray(data)) {
            failures.push({ admission_number: student.admission_number ?? null, full_name: student.full_name ?? null, stage: "credential_lookup" });
            continue;
          }
          if (data.length === 0) { missing++; continue; }
          if (data.length !== 1) {
            failures.push({ admission_number: student.admission_number ?? null, full_name: student.full_name ?? null, stage: "multiple_active_credentials" });
            continue;
          }

          const row = data[0];
          if (row.encryption_key_version !== 1) throw new Error("Unsupported encryption key version.");
          const tokenHash = fromPgBytea(row.token_hash);
          const ciphertext = fromPgBytea(row.encrypted_token);
          const nonce = fromPgBytea(row.encryption_nonce);
          const aad = new TextEncoder().encode(`${row.pupil_id}:${toHex(tokenHash)}`);
          const plaintext = await crypto.subtle.decrypt(
            { name: "AES-GCM", iv: toArrayBuffer(nonce), additionalData: toArrayBuffer(aad), tagLength: 128 },
            key,
            toArrayBuffer(ciphertext),
          );
          const token = new TextDecoder().decode(plaintext);
          const verifiedHash = await sha256(new TextEncoder().encode(token));
          if (toHex(verifiedHash) !== toHex(tokenHash)) throw new Error("Credential integrity verification failed.");
          cards.push({
            student_id: student.id,
            admission_number: student.admission_number ?? null,
            full_name: student.full_name ?? null,
            class_name: student.class_name ?? null,
            qr_token: token,
          });
        } catch {
          failures.push({ admission_number: student.admission_number ?? null, full_name: student.full_name ?? null, stage: "decryption_or_integrity" });
        }
      }

      return reply(req, 200, {
        action: "bulk_reprint",
        total_active_pupils: count ?? (students?.length ?? 0),
        cards,
        cards_ready: cards.length,
        credentials_missing: missing,
        failed: failures.length,
        failures,
        note: "Raw tokens are returned only to the authenticated proprietor or administrator for immediate card printing. Do not store or share this response.",
      });
    }

    if (payload.action === "reprint") {
      const { data, error } = await supabase.rpc(
        "staff_get_student_qr_credential_ciphertext",
        { p_student_id: payload.student_id },
      );
      if (error) return reply(req, 400, { error: "Could not retrieve the active QR credential." });
      if (!Array.isArray(data) || data.length !== 1) {
        return reply(req, 404, { error: "No active QR credential was found for this pupil." });
      }

      const row = data[0];
      if (row.encryption_key_version !== 1) {
        return reply(req, 409, { error: "This QR credential uses an unsupported encryption key version." });
      }
      const tokenHash = fromPgBytea(row.token_hash);
      const ciphertext = fromPgBytea(row.encrypted_token);
      const nonce = fromPgBytea(row.encryption_nonce);
      const aad = new TextEncoder().encode(
        `${row.pupil_id}:${toHex(tokenHash)}`,
      );
      const plaintext = await crypto.subtle.decrypt(
        { name: "AES-GCM", iv: toArrayBuffer(nonce), additionalData: toArrayBuffer(aad), tagLength: 128 },
        key,
        toArrayBuffer(ciphertext),
      );
      const token = new TextDecoder().decode(plaintext);
      const verifiedHash = await sha256(new TextEncoder().encode(token));
      if (toHex(verifiedHash) !== toHex(tokenHash)) {
        return reply(req, 500, { error: "QR credential integrity verification failed." });
      }
      return reply(req, 200, { student_id: row.pupil_id, qr_token: token, reprinted: true });
    }

    if (payload.action === "issue") {
      const { data: existing, error: existingError } = await supabase.rpc(
        "staff_get_student_qr_credential_ciphertext",
        { p_student_id: payload.student_id },
      );
      if (existingError || !Array.isArray(existing)) {
        return reply(req, 400, { error: "Could not check whether this pupil already has an active QR credential." });
      }
      if (existing.length === 1) {
        return reply(req, 200, { action: "issue", student_id: payload.student_id, already_issued: true });
      }
      if (existing.length > 1) {
        return reply(req, 409, { error: "Multiple active QR credentials exist for this pupil. Please ask the proprietor to investigate." });
      }
    }

    const credential = await createCredentialData(payload.student_id!, key);
    const rpcName = payload.action === "replace"
      ? "staff_replace_student_qr_credential_encrypted"
      : "staff_store_student_qr_credential";
    const rpcArgs = payload.action === "replace"
      ? {
          p_student_id: payload.student_id,
          p_token_hash: toPgBytea(credential.tokenHash),
          p_encrypted_token: toPgBytea(credential.encrypted),
          p_encryption_nonce: toPgBytea(credential.nonce),
          p_reason: payload.reason!.trim(),
        }
      : {
          p_student_id: payload.student_id,
          p_token_hash: toPgBytea(credential.tokenHash),
          p_encrypted_token: toPgBytea(credential.encrypted),
          p_encryption_nonce: toPgBytea(credential.nonce),
        };

    const { data, error } = await supabase.rpc(rpcName, rpcArgs);
    if (error) {
      return reply(req, 400, {
        error: payload.action === "replace"
          ? "Could not replace the pupil QR credential."
          : "Could not issue the pupil QR credential.",
      });
    }
    if (!Array.isArray(data) || data.length !== 1) {
      return reply(req, 500, { error: "The database returned an unexpected credential result." });
    }

    return reply(req, 200, {
      credential_id: data[0].credential_id,
      student_id: data[0].pupil_id,
      issued_at: data[0].issued_at,
      qr_token: credential.token,
      replaced: payload.action === "replace",
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : "Unexpected QR processing error.";
    if (message.includes("not configured") || message.includes("must decode") ||
        message.includes("valid base64")) {
      return reply(req, 503, { error: "QR encryption is not configured correctly." });
    }
    return reply(req, 500, { error: "QR credential processing failed safely." });
  }
});
