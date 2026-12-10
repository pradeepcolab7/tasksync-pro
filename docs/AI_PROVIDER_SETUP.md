# AI Provider Setup

TaskSync Pro works 100% offline without AI using `AiAssistantService.parseDeterministic`.
To enable optional AI assistance:
- **Google Gemini / OpenAI**: Set `GEMINI_API_KEY` or `OPENAI_API_KEY` in Supabase Edge Function secrets (`ai-assistant-proxy`). Daily token limits are enforced per user (`ai_daily_token_limit`).
- **Local Ollama**: Run Ollama locally and configure your endpoint in Settings.
- **Privacy**: Private tasks/notes are never sent to external AI providers unless explicitly opted in.
