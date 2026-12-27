# FR-08 | Mawar Cake House public QR menu

Static, English-only customer menu. No login, installation, customer order,
payment, points, receipts or device storage.

## Run locally

From the Ventora repository root:

    python -m http.server 8081 --bind 127.0.0.1 --directory qr-menu

Open http://127.0.0.1:8081/ in a browser.

## Hosting (SDS 6.4 / Technical Manual)

Use the existing Netlify static site, publishing the qr-menu directory
with no build command. The existing QR code points to:

https://benevolent-elf-19fcbc.netlify.app/

Do not encode localhost or create a replacement customer QR.

## Public data

The customer menu uses only read-only GET requests to public_menu with the
public Supabase publishable key. It groups items by category, supports search,
displays each size and its price in RM from integer sen, and can display pack
weight and count units when the view supplies those fields. No stock quantities,
loyalty points or customer records are shown.

The page polls every 60 seconds and retains the last successful data in memory
when a request fails. It shows the last updated time. With no successful data,
it shows an offline or unavailable message rather than invented products.
A missing product photo uses images/placeholder.svg. The approved combined
halal/Muslim-owned image is loaded from the shop-assets bucket using the
existing halal_logo_path setting, if configured.

## Pending backend and deployment checks

The live public_menu view currently supplies name, category, description,
photo_url and sizes with label and price_sen. It does not yet supply the
required sold_out flag, display_unit, size pricing_basis or pack weight.
The frontend shows availability as not confirmed with the old view.
The backend must expose the new public fields without internal identifiers,
stock counts, loyalty points or customer data. The approved images and logo
must be uploaded by the authorised staff or owner through the app.

Verify TC-38 on a phone, the actual sold-out change within 60 seconds,
one-size and multi-size products, count and 300 g weight packs, 200% text,
48 px controls, and offline handling before release. Do not mark live
acceptance tests passed until the team has supplied the required data.

## Review follow-up

The poster preview is intentionally disabled; `menu-data.js` is no longer loaded. Failed requests retain the last successful public menu, or show an unavailable message if no data has loaded.

Anonymous GET for `halal_logo_path` returned HTTP 200 with zero rows on 27 December 2026. The approved logo and its anonymous visibility still need to be confirmed with the team.