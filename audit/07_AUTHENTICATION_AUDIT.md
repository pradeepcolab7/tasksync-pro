# 07 — Authentication Audit (V3.0)

- **Public Landing Page (`/` & `/#/landing`)**: Unauthenticated visitors land on `LandingScreen`; private routes (`/dashboard`, `/tasks`, `/calendar`, `/projects`, `/admin`, etc.) are guarded by `GoRouter.redirect` and redirect to `/landing`.
- **Split-Screen Auth (`/#/auth`)**:
  - Desktop split-screen branding + form; single-column mobile layout.
  - Registration validates Full Name, Email, Password (`>= 8` chars, strength meter `Weak`/`Fair`/`Strong`), Confirm Password, and Terms/Privacy Policy acceptance.
  - Login supports Email/Password, Passwordless Email OTP (`shouldCreateUser: false`), Forgot Password (`/forgot-password`), and unverified-email redirect to `/verify-email`.
- **Supabase Auth**: Uses `AuthFlowType.pkce`; no plaintext password storage in app code or local SQLite.
