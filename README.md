# Pastryex × Sweetex Coupon Management System

Owner-only coupon dashboard with bulk activation, QR scanning inside the dashboard, one-time redemption, Excel export and printable QR coupons.

## Brand order
The uploaded original logos are preserved as image assets and shown in this order everywhere:
1. Pastryex
2. Sweetex

## Business rules implemented
- Annual batch: 2,000 coupons, serials 0001–2000.
- Coupons start as `unissued`. Giving a printed coupon to a customer does not require scanning.
- At the end of the day, owner bulk-activates a serial range (e.g. 1–20) or individually selected coupons.
- Activation date is the database date on activation; expiry is three calendar months later.
- Food: 5% discount only when food subtotal is **greater than ₹699** (₹700 or more in whole rupees).
- Cakes: 10% discount, no minimum; cake subtotal must be greater than zero.
- Mixed bills are supported. Owner selects exactly one category; discount applies only to that category subtotal.
- QR scanning only validates and loads the coupon. Redemption happens only after owner presses Confirm Redeem.
- A coupon can be redeemed only once. Database row locking prevents simultaneous duplicate redemption.

## Stack
- Vite + React frontend
- Supabase Auth, PostgreSQL, Row Level Security and atomic Postgres functions
- Render Static Site deployment
- QR scanner runs in the owner dashboard using the phone camera (HTTPS required)
- Excel export (.xlsx) and browser-printable coupon sheets

## 1. Create Supabase project
1. Create a Supabase project.
2. Open SQL Editor and run the entire `supabase/schema.sql`.
3. In Authentication settings, turn **off public sign-ups**.
4. In Authentication > Users, create the owner account(s) manually. No staff accounts.
5. Copy Project URL and anon/public key from Project Settings > API.

## 2. Run locally
```bash
npm install
cp .env.example .env
```
Put your Supabase Project URL and anon/public key into `.env`, then:
```bash
npm run dev
```
Open the local URL shown by Vite. Sign in with the owner account created in Supabase.

## 3. Generate coupon batch
After login, click **Generate 2,000 coupons** once. This creates PX-2027-0001 through PX-2027-2000. The database prevents duplicate serials. The current UI batch year is 2027; change `p_year` in `src/App.jsx` if generating a different year, and use a fresh batch/database design if you need a second annual series.

## 4. Print coupons
Click **Print coupons** from Overview. Browser print dialog opens a printable A4 sheet. Use Save as PDF or print. The print layout uses the uploaded logos in the order Pastryex first, Sweetex second.
Print only after generating the batch. The print action currently prints the unissued coupons if any; if none, it prints the current register.

## 5. Deploy to Render from GitHub
1. Create a private GitHub repository and upload the project files.
2. In Render, choose **New > Static Site**, connect the repository.
3. Build command: `npm install && npm run build`
4. Publish directory: `dist`
5. Add environment variables:
   - `VITE_SUPABASE_URL` = Supabase Project URL
   - `VITE_SUPABASE_ANON_KEY` = Supabase anon/public key
6. Deploy. Render gives one HTTPS URL. Use that URL for owner login and the built-in scanner.
7. In Supabase Authentication > URL Configuration, add the Render URL to Site URL and Redirect URLs.

## Security notes
- Never put Supabase `service_role` key in this frontend or GitHub.
- Only the Supabase anon/public key belongs in the browser.
- Disable public sign-ups and create owner accounts manually.
- Keep repository private if preferred. Use strong owner passwords and enable MFA in Supabase if available.
- Do not share owner credentials in chat.
- Camera scanning requires HTTPS; Render provides HTTPS.

## Before using real customers
Test with a few sample coupons:
1. Generate batch.
2. Activate 1–3.
3. Confirm activation/expiry dates.
4. Test food subtotal ₹699 (must fail), ₹700 (must pass).
5. Test cake ₹200 (₹20 discount).
6. Test mixed bill and choose only one category.
7. Redeem once; scan again and verify it cannot redeem again.
8. Test expiry and export.
