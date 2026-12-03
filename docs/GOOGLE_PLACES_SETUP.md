# Google Places Setup, Quotas & Cost Protection Guide (V6.3.1 Preparation)

**Note:** Google Places is NOT active in V6.3 (`1.5.3`). This guide documents the required Google Cloud configuration and financial safeguards for **V6.3.1**.

## 1. Pricing & Free Monthly Caps (Pay-As-You-Go)

Google Maps Platform provides per-SKU free monthly usage caps (resetting on the 1st of each month, no rollover):
- **Places UI Kit — Autocomplete Per Session (Essentials):** 10,000 free sessions/month; overage from ~\$10.00 / 1,000 sessions.
- **Places UI Kit — Query (Place Details / Place Search Essentials):** 10,000 free requests/month; overage from ~\$1.00 / 1,000 requests.

## 2. Mandatory Financial Safeguards Before Enabling

1. **Restrict Enabled APIs:** Enable ONLY `Places API (New)` / `Places UI Kit` on the Google Cloud project.
2. **Hard Quotas in Google Cloud Console:** Set explicit daily/monthly per-API request quotas strictly below the free cap (e.g., 250 requests/day) so billing cannot run away.
3. **Budget Alerts:** Configure Google Cloud Billing budget alerts (e.g., \$1, \$5, \$10). *Important:* Budget alerts notify by email and do **not** automatically stop billing on their own — hard API quotas are mandatory!
4. **Local App Counter Disclaimer:** Any in-app request counter is an advisory local estimate only and is NOT an authoritative Google Cloud billing meter.
5. **API Key & SideStore Bundle ID Restriction:**
   - Restrict the API key to iOS apps (`cz.novamaps.ios` — note that SideStore free-account signing may append a team suffix to the bundle ID on device; verify the actual installed bundle ID in SideStore when configuring iOS bundle restrictions).
   - Store user-entered keys exclusively in iOS Keychain (never in `UserDefaults`, git, `Info.plist`, logs, or CI artifacts). Note that Keychain protects the key at rest on-device, but no client-side storage can guarantee absolute secrecy against a determined reverse-engineer — hence API restrictions and hard cloud quotas are essential.
