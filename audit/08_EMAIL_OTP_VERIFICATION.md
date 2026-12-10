# 08 — Email OTP Verification & SMTP Setup Guide (V3.0)

- **UI & Flow (`/#/verify-email`)**:
  - Displays masked email (`pr***@example.com`), 6-digit numeric OTP input, 60-second resend cooldown, Change Email option, and explicit notice that email verification establishes email ownership.
  - Calls Supabase `verifyOTP(type: OtpType.signup)` / `OtpType.email` and `resend(type: OtpType.signup)`.
- **Branded Templates Created**:
  - `supabase/templates/confirm_signup.html`
  - `supabase/templates/magic_link_otp.html`
  - `supabase/templates/recovery.html`
- **External Production SMTP Action Required**:
  - Configure Resend SMTP under Supabase **Project Settings -> Authentication -> SMTP Settings**, verify your sender domain, paste the templates into **Authentication -> Email Templates**, and set OTP expiry to 300–600 seconds.
