// TaskSync Pro — Supabase Edge Function: Encrypted Private GitHub Backup
// Uses AES-256-GCM authenticated encryption + GitHub App installation token.
import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function toBase64(bytes: Uint8Array): string {
  let binary = "";
  for (let i = 0; i < bytes.length; i++) binary += String.fromCharCode(bytes[i]);
  return btoa(binary);
}

function fromBase64(b64: string): Uint8Array {
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

async function sha256Hex(data: Uint8Array): Promise<string> {
  const hash = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(hash)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function encryptAes256Gcm(plaintext: Uint8Array, keyB64: string): Promise<{ ciphertextB64: string; ivB64: string }> {
  const rawKey = fromBase64(keyB64);
  if (rawKey.length !== 32) throw new Error("BACKUP_MASTER_KEY_B64 must decode to 32 bytes (256 bits)");
  const cryptoKey = await crypto.subtle.importKey("raw", rawKey, "AES-GCM", false, ["encrypt"]);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const encrypted = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-GCM", iv }, cryptoKey, plaintext));
  return { ciphertextB64: toBase64(encrypted), ivB64: toBase64(iv) };
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const masterKeyB64 = Deno.env.get("BACKUP_MASTER_KEY_B64") ?? "";
    const keyVersion = Deno.env.get("BACKUP_KEY_VERSION") ?? "v1";
    const repoOwner = Deno.env.get("GITHUB_BACKUP_REPO_OWNER") ?? "";
    const repoName = Deno.env.get("GITHUB_BACKUP_REPO_NAME") ?? "TaskSync-Pro-Data";
    const githubToken = Deno.env.get("GITHUB_APP_INSTALLATION_TOKEN") ?? "";

    const authHeader = req.headers.get("Authorization") ?? "";
    if (!authHeader.includes(serviceRoleKey)) {
      const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
      const userClient = createClient(supabaseUrl, supabaseAnonKey, { global: { headers: { Authorization: authHeader } } });
      const { data: { user } } = await userClient.auth.getUser();
      if (!user) return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401, headers: corsHeaders });
    }

    if (!masterKeyB64 || !repoOwner || !githubToken) {
      return new Response(
        JSON.stringify({
          error: "Encrypted GitHub backup secrets are not fully configured.",
          required_secrets: ["BACKUP_MASTER_KEY_B64", "GITHUB_BACKUP_REPO_OWNER", "GITHUB_APP_INSTALLATION_TOKEN"],
        }),
        { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const { backup_type = "manual" } = await req.json().catch(() => ({}));
    const admin = createClient(supabaseUrl, serviceRoleKey);

    const tables = ["profiles", "workspaces", "workspace_members", "projects", "tasks", "calendars", "calendar_events", "notes", "manuscripts", "habits", "goals"];
    const snapshotData: Record<string, unknown[]> = {};
    const recordCounts: Record<string, number> = {};

    for (const t of tables) {
      const { data, error } = await admin.from(t).select("*");
      if (error) throw new Error(`Export failed for ${t}: ${error.message}`);
      snapshotData[t] = data ?? [];
      recordCounts[t] = (data ?? []).length;
    }

    const payloadBytes = new TextEncoder().encode(JSON.stringify({ schema_version: "1.0.0", exported_at: new Date().toISOString(), tables: snapshotData }));
    const plaintextSha256 = await sha256Hex(payloadBytes);
    const { ciphertextB64, ivB64 } = await encryptAes256Gcm(payloadBytes, masterKeyB64);

    const stamp = new Date().toISOString().replace(/[:.]/g, "-");
    const folder = ["daily", "weekly", "monthly"].includes(backup_type) ? backup_type : "daily";
    const snapshotPath = `snapshots/${folder}/backup-${stamp}.enc.json`;
    const manifestPath = `manifests/manifest-${stamp}.json`;

    const encryptedEnvelope = JSON.stringify({
      algorithm: "AES-256-GCM",
      key_version: keyVersion,
      iv_b64: ivB64,
      plaintext_sha256: plaintextSha256,
      ciphertext_b64: ciphertextB64,
    });

    const manifest = {
      schema_version: "1.0.0",
      backup_type,
      created_at: new Date().toISOString(),
      snapshot_path: snapshotPath,
      encryption_algorithm: "AES-256-GCM",
      key_version: keyVersion,
      plaintext_sha256: plaintextSha256,
      record_counts: recordCounts,
    };

    const pushFile = async (path: string, content: string, message: string) => {
      const res = await fetch(`https://api.github.com/repos/${repoOwner}/${repoName}/contents/${path}`, {
        method: "PUT",
        headers: {
          Authorization: `Bearer ${githubToken}`,
          Accept: "application/vnd.github+json",
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ message, content: toBase64(new TextEncoder().encode(content)) }),
      });
      if (!res.ok) throw new Error(`GitHub upload failed (${path}): ${await res.text()}`);
    };

    await pushFile(snapshotPath, encryptedEnvelope, `chore(backup): encrypted ${backup_type} snapshot ${stamp}`);
    await pushFile(manifestPath, JSON.stringify(manifest, null, 2), `chore(backup): manifest ${stamp}`);

    await admin.from("backup_metadata").insert({
      backup_type,
      repository_path: `${repoOwner}/${repoName}/${snapshotPath}`,
      manifest_sha256: plaintextSha256,
      encryption_algorithm: "AES-256-GCM",
      key_version: keyVersion,
      schema_version: "1.0.0",
      record_counts: recordCounts,
      status: "verified",
      completed_at: new Date().toISOString(),
    });

    return new Response(JSON.stringify({ status: "verified", snapshot_path: snapshotPath, record_counts: recordCounts }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
