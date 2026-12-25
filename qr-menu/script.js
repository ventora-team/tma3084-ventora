const menu = document.querySelector("#menu"),
  search = document.querySelector("#search"),
  category = document.querySelector("#category"),
  statusText = document.querySelector("#status");
let products = [];
const money = (v) => "RM " + Number(v).toFixed(2);
function render() {
  menu.replaceChildren();
  const q = search.value.trim().toLowerCase();
  const rows = products.filter(
    (p) =>
      (category.value === "" || p.category === category.value) &&
      [p.name, p.category, p.description].join(" ").toLowerCase().includes(q),
  );
  document.querySelector("#empty").hidden = rows.length > 0;
  for (const p of rows) {
    const card = document.createElement("article"),
      img = document.createElement("img"),
      body = document.createElement("div");
    img.alt = p.name;
    img.loading = "lazy";
    img.src = p.photo || "images/placeholder.svg";
    img.onerror = () => {
      img.onerror = null;
      img.src = "images/placeholder.svg";
    };
    card.append(img, body);
    for (const [tag, value, cls] of [
      ["small", p.category],
      ["h3", p.name],
      ["p", p.description],
      [
        "p",
        p.priceText || (p.price == null ? "Contact for price" : money(p.price)),
        "price",
      ],
    ]) {
      if (!value) continue;
      const el = document.createElement(tag);
      el.textContent = value;
      if (cls) el.className = cls;
      body.append(el);
    }
    menu.append(card);
  }
}
function setProducts(rows) {
  products = rows;
  category.replaceChildren(new Option("All Categories", ""));
  for (const c of [...new Set(rows.map((p) => p.category))].sort())
    category.add(new Option(c, c));
  render();
}
search.addEventListener("input", render);
category.addEventListener("change", render);
async function load() {
  try {
    const r = await fetch(
      SUPABASE_URL + "/rest/v1/public_menu?select=*&order=name.asc",
      { headers: { apikey: SUPABASE_ANON_KEY } },
    );
    if (!r.ok) throw Error("HTTP " + r.status);
    const rows = await r.json();
    if (!Array.isArray(rows)) throw Error("Invalid response");
    if (rows.length) {
      setProducts(
        rows.map((p) => ({
          name: p.name,
          category: p.category || "Other",
          description: p.description,
          photo: p.photo_url,
          priceText: (p.sizes || [])
            .map((s) => s.label + ": " + money(s.price_sen / 100))
            .join(" · "),
        })),
      );
      statusText.textContent = "Live menu";
      return;
    }
    statusText.textContent =
      "Preview menu from supplied posters — current prices and availability not verified.";
  } catch (e) {
    statusText.textContent =
      "Live menu unavailable — showing poster-based preview.";
    console.warn(e);
  }
  setProducts(POSTER_MENU);
}
load();

// Shop-wide halal logo, shown small in the corner. No logo is fine: the page
// works without it.
async function loadHalalLogo() {
  try {
    const r = await fetch(
      SUPABASE_URL + "/rest/v1/shop_settings?select=value&key=eq.halal_logo_path",
      { headers: { apikey: SUPABASE_ANON_KEY } },
    );
    if (!r.ok) return;
    const [row] = await r.json();
    if (!row) return;
    const logo = document.querySelector("#halal-logo");
    logo.src = SUPABASE_URL + "/storage/v1/object/public/shop-assets/" + row.value;
    logo.hidden = false;
  } catch (_) {
    // Leave the logo hidden.
  }
}
loadHalalLogo();
