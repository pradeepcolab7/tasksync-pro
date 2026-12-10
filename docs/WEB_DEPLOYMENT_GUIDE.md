# Web Deployment Guide

1. Build production web assets: `scripts\10_BUILD_WEB_RELEASE.bat` (`flutter build web --release`).
2. Output directory: `build\web\`.
3. Host over HTTPS on Firebase Hosting, Cloudflare Pages, Netlify, or Vercel with SPA fallback (`/* -> /index.html`).
4. Note: Browser IndexedDB/WASM storage is subject to browser quota and site-data clearing; configure Supabase for persistent cloud sync.
