// TaskSync Pro — Supabase Edge Function: Google Calendar Sync
// Keeps Google OAuth Client Secret & Refresh Tokens strictly server-side.
import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const googleClientId = Deno.env.get("GOOGLE_OAUTH_CLIENT_ID") ?? "";
    const googleClientSecret = Deno.env.get("GOOGLE_OAUTH_CLIENT_SECRET") ?? "";

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Missing Authorization header" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const userClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user }, error: userError } = await userClient.auth.getUser();
    if (userError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json();
    const action = body.action as string;

    if (!googleClientId || !googleClientSecret) {
      return new Response(
        JSON.stringify({
          error: "Google Calendar OAuth is not configured on this server.",
          required_secrets: ["GOOGLE_OAUTH_CLIENT_ID", "GOOGLE_OAUTH_CLIENT_SECRET"],
        }),
        { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);

    if (action === "exchange_code") {
      const { code, redirect_uri } = body;
      const tokenRes = await fetch("https://oauth2.googleapis.com/token", {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: new URLSearchParams({
          code,
          client_id: googleClientId,
          client_secret: googleClientSecret,
          redirect_uri,
          grant_type: "authorization_code",
        }),
      });
      const tokenData = await tokenRes.json();
      if (!tokenRes.ok) {
        return new Response(JSON.stringify({ error: "OAuth exchange failed", details: tokenData }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const userInfoRes = await fetch("https://www.googleapis.com/oauth2/v2/userinfo", {
        headers: { Authorization: `Bearer ${tokenData.access_token}` },
      });
      const userInfo = await userInfoRes.json();

      await adminClient.from("calendar_integrations").upsert({
        user_id: user.id,
        provider: "google",
        external_account_email: userInfo.email ?? "unknown",
        encrypted_refresh_token: tokenData.refresh_token ?? null,
        status: "connected",
        last_synced_at: new Date().toISOString(),
      }, { onConflict: "user_id,provider,external_account_email" });

      return new Response(JSON.stringify({ status: "connected", email: userInfo.email }), {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (action === "sync_now") {
      const { integration_id, workspace_id, calendar_id } = body;
      const { data: integration } = await adminClient
        .from("calendar_integrations")
        .select("*")
        .eq("id", integration_id)
        .eq("user_id", user.id)
        .single();

      if (!integration || !integration.encrypted_refresh_token) {
        return new Response(JSON.stringify({ error: "Integration not found or token expired" }), {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const refreshRes = await fetch("https://oauth2.googleapis.com/token", {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: new URLSearchParams({
          client_id: googleClientId,
          client_secret: googleClientSecret,
          refresh_token: integration.encrypted_refresh_token,
          grant_type: "refresh_token",
        }),
      });
      const refreshed = await refreshRes.json();
      if (!refreshRes.ok) {
        await adminClient.from("calendar_integrations").update({ status: "expired", last_error: refreshed.error_description ?? "Token expired" }).eq("id", integration.id);
        return new Response(JSON.stringify({ error: "Google token expired; reconnect required" }), {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const eventsUrl = new URL("https://www.googleapis.com/calendar/v3/calendars/primary/events");
      eventsUrl.searchParams.set("singleEvents", "true");
      eventsUrl.searchParams.set("maxResults", "100");
      if (integration.sync_token) {
        eventsUrl.searchParams.set("syncToken", integration.sync_token);
      } else {
        eventsUrl.searchParams.set("timeMin", new Date(Date.now() - 30 * 86400 * 1000).toISOString());
      }

      const gRes = await fetch(eventsUrl.toString(), {
        headers: { Authorization: `Bearer ${refreshed.access_token}` },
      });
      const gData = await gRes.json();

      let importedCount = 0;
      for (const item of gData.items ?? []) {
        if (item.status === "cancelled") {
          await adminClient.from("calendar_events").update({ is_deleted: true, deleted_at: new Date().toISOString() })
            .eq("workspace_id", workspace_id)
            .eq("external_provider", "google")
            .eq("external_event_id", item.id);
          continue;
        }
        const startAt = item.start?.dateTime ?? (item.start?.date ? `${item.start.date}T00:00:00Z` : null);
        const endAt = item.end?.dateTime ?? (item.end?.date ? `${item.end.date}T23:59:59Z` : null);
        if (!startAt || !endAt) continue;

        const { data: existing } = await adminClient
          .from("calendar_events")
          .select("id")
          .eq("workspace_id", workspace_id)
          .eq("external_provider", "google")
          .eq("external_event_id", item.id)
          .maybeSingle();

        if (!existing) {
          await adminClient.from("calendar_events").insert({
            calendar_id,
            workspace_id,
            creator_id: user.id,
            title: item.summary ?? "Google Event",
            description: item.description ?? "",
            location: item.location ?? "",
            start_at: startAt,
            end_at: endAt,
            is_all_day: Boolean(item.start?.date),
            external_provider: "google",
            external_event_id: item.id,
            external_etag: item.etag ?? null,
          });
          importedCount++;
        }
      }

      await adminClient.from("calendar_integrations").update({
        sync_token: gData.nextSyncToken ?? integration.sync_token,
        last_synced_at: new Date().toISOString(),
        status: "connected",
        last_error: null,
      }).eq("id", integration.id);

      return new Response(JSON.stringify({ status: "synced", imported: importedCount }), {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify({ error: "Unsupported action" }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
