# FR-08 | Mawar Cake House public QR menu

This is a static, read-only menu. Search by item name or choose a category.
No account is required to view it.

## Run locally

From the Ventora repository root:

    python -m http.server 8080 --directory qr-menu

Open http://localhost:8080. Use a local web server rather than double-clicking
the HTML file. Keep config.js limited to the team's Supabase project URL and
public anonymous/publishable key. Never add a service-role key.

## Deploy to Netlify

Use the existing Netlify site. The publish directory is qr-menu; this is
static HTML, CSS, and JavaScript, so leave the build command blank. For a manual
deploy, upload the contents of qr-menu, with index.html at the top level.
After deployment, open the HTTPS URL and test menu loading, search, category
filtering, and a phone scan. Encode that HTTPS URL, not localhost, in the QR code.
Known prototype URL: https://benevolent-elf-19fcbc.netlify.app/

## Data and fallback

The web page reads GET /rest/v1/public_menu using the public key. This is the
team's read-only Supabase view, defined in the public_menu migration under
supabase/migrations. It provides the published item fields and sizes, rather
than exposing the underlying product records. No database writes are used.

An empty result or a request failure shows the poster-based preview. The
preview is not an authoritative statement of current prices or availability.
Prices are transcribed from the supplied material; the birthday cake price is
not inferred where it was not shown.

## Image provenance

The images referenced by menu-data.js are cropped from poster material supplied
for the prototype. The original URLs and permission to republish individual
photos have not been verified; confirm those with the team before customer
release. images/placeholder.svg is the generic fallback, not a product photo.
Live images, when provided, come from the photo_url values returned by the
team's public menu view.
