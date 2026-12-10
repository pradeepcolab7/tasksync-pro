// TaskSync Pro — Supabase Edge Function: Provider-Independent AI Assistant Proxy
// Enforces daily token limits, privacy opt-in, and keeps API keys strictly server-side.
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

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Missing Authorization" }), { status: 401, headers: corsHeaders });
    }

    const userClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user }, error: userError } = await userClient.auth.getUser();
    if (userError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401, headers: corsHeaders });
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);
    const { data: settings } = await adminClient.from("user_settings").select("*").eq("user_id", user.id).single();

    if (!settings?.ai_enabled) {
      return new Response(JSON.stringify({ error: "AI Assistant is disabled in your privacy settings." }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const todayStart = new Date();
    todayStart.setUTCHours(0, 0, 0, 0);
    const { data: usageRows } = await adminClient
      .from("ai_usage_logs")
      .select("prompt_tokens, completion_tokens")
      .eq("user_id", user.id)
      .gte("created_at", todayStart.toISOString());

    const usedTokens = (usageRows ?? []).reduce((acc, r) => acc + (r.prompt_tokens ?? 0) + (r.completion_tokens ?? 0), 0);
    if (usedTokens >= (settings.ai_daily_token_limit ?? 20000)) {
      return new Response(JSON.stringify({ error: "Daily AI token limit reached." }), {
        status: 429,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { prompt, feature_name = "task_parse", provider = settings.ai_provider } = await req.json();
    const systemPrompt = "You are TaskSync Pro AI Assistant. Extract structured JSON with fields: title, description, priority (critical|urgent|high|medium|low), due_iso (nullable ISO8601 in Asia/Kolkata +05:30), reminder_minutes_before (integer nullable), category, subtasks (string array). Return ONLY valid JSON.";

    let resultText = "";
    let modelName = "";

    if (provider === "openai") {
      const apiKey = Deno.env.get("OPENAI_API_KEY");
      if (!apiKey) throw new Error("OPENAI_API_KEY not configured on server");
      modelName = "gpt-4o-mini";
      const res = await fetch("https://api.openai.com/v1/chat/completions", {
        method: "POST",
        headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          model: modelName,
          response_format: { type: "json_object" },
          messages: [{ role: "system", content: systemPrompt }, { role: "user", content: prompt }],
        }),
      });
      const json = await res.json();
      resultText = json.choices?.[0]?.message?.content ?? "{}";
    } else if (provider === "gemini") {
      const apiKey = Deno.env.get("GEMINI_API_KEY");
      if (!apiKey) throw new Error("GEMINI_API_KEY not configured on server");
      modelName = "gemini-2.0-flash";
      const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${modelName}:generateContent?key=${apiKey}`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [{ parts: [{ text: `${systemPrompt}\n\nUser request: ${prompt}` }] }],
          generationConfig: { responseMimeType: "application/json" },
        }),
      });
      const json = await res.json();
      resultText = json.candidates?.[0]?.content?.parts?.[0]?.text ?? "{}";
    } else {
      return new Response(JSON.stringify({ error: `Provider '${provider}' must be handled locally (Ollama) or configured on server.` }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    await adminClient.from("ai_usage_logs").insert({
      user_id: user.id,
      provider,
      model_name: modelName,
      feature_name,
      prompt_tokens: Math.ceil(prompt.length / 4),
      completion_tokens: Math.ceil(resultText.length / 4),
    });

    return new Response(resultText, { headers: { ...corsHeaders, "Content-Type": "application/json" } });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
