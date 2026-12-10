# Web Deployment Guide

1. Build production web assets: `scripts\10_BUILD_WEB_RELEASE.bat`. The build uses content-hashed entrypoints so browsers receive new code after each deployment instead of retaining a stale service-worker bundle.
2. Output directory: `build\web\`.
3. Host over HTTPS on Firebase Hosting, Cloudflare Pages, Netlify, or Vercel with SPA fallback (`/* -> /index.html`).
4. Note: Browser IndexedDB/WASM storage is subject to browser quota and site-data clearing; configure Supabase for persistent cloud sync.
