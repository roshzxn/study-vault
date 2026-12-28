# Study Vault Public Website (for Google OAuth Verification)

Static zero-build website hosting the required **Homepage**, **Privacy Policy**, and **Terms of Service** for Google OAuth verification (`com.mif.studyvault`).

## Before Publishing (30 seconds)
Replace `SUPPORT_EMAIL_HERE` in `privacy.html` and `terms.html` with your real public support email address (e.g. `support@yourdomain.com` or your developer Gmail).

## Option A — GitHub Pages (Free)
1. Push this repo to GitHub (`roshzxn/study-vault`).
2. Host `site/` using **Vercel** or **Cloudflare Pages** (recommended for clean root URLs):
   - **Framework Preset:** None / Static HTML
   - **Root Directory:** `site`
   - **Build Command:** *(leave empty)*
   - **Output Directory:** `.`
3. Attach a domain you own (recommended for **Google Search Console Domain Verification**).

## URLs to Paste into Google Auth Platform → Branding
- **Application home page:** `https://<your-domain>/`
- **Privacy policy link:** `https://<your-domain>/privacy.html`
- **Terms of service link:** `https://<your-domain>/terms.html`

## Sensitive-Only Public Build Command (Free Verification, No `drive.readonly`)
```bash
flutter build apk --release \
  --dart-define=GOOGLE_CLASSROOM_WEB_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com
```
*(Do **not** pass `ENABLE_GOOGLE_DRIVE_DOWNLOAD=true` on public Play Store / GitHub releases unless you complete Google's restricted-scope verification + CASA assessment.)*
