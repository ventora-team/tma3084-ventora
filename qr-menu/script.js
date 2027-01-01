const menu = document.querySelector("#menu");
const search = document.querySelector("#search");
const category = document.querySelector("#category");
const statusText = document.querySelector("#status");
const empty = document.querySelector("#empty");
const FALLBACK_IMAGE = "images/placeholder.svg";
let products = [];
let lastUpdated = null;
let loading = false;
let partialSchema = false;

function money(sen) {
  const raw = String(sen ?? "");
  if (!/^\d+$/.test(raw)) return "Contact for price";
  const value = BigInt(raw);
  return "RM " + (value / 100n) + "." + String(value % 100n).padStart(2, "0");
}

function formatWeight(grams, unit) {
  const raw = String(grams ?? "");
  if (!/^\d+$/.test(raw)) return "";
  const value = BigInt(raw);
  if (value <= 0n) return "";
  if (String(unit).toLowerCase() !== "kg") return value + " g";
  const fraction = String(value % 1000n).padStart(3, "0").replace(/0+$/, "");
  return (value / 1000n) + (fraction ? "." + fraction : "") + " kg";
}

function sizeText(size, product) {
  const label = size.label || "Standard";
  const unit = size.display_unit || product.display_unit || "";
  const basis = String(size.pricing_basis || "").toLowerCase();
  const weight = formatWeight(size.pack_weight_grams ?? size.pack_weight_g, unit);
  const count = basis === "count" || ["piece", "unit", "pcs"].includes(String(unit).toLowerCase());
  const suffix = count
    ? " per " + (["piece", "pcs"].includes(String(unit).toLowerCase()) ? "piece" : "unit")
    : "";
  return label + ": " + money(size.price_per_pack_sen ?? size.price_sen) + suffix
    + (weight ? " (" + weight + ")" : "");
}

function availability(p) {
  if (p.sold_out === true) return "Sold out";
  if (p.out_of_stock === true || p.available === false || p.is_available === false) return "Out of stock";
  if (p.available === true || p.is_available === true || p.sold_out === false || p.out_of_stock === false) return "Available";
  return "Availability not confirmed";
}

function photoUrl(value) {
  if (!value) return FALLBACK_IMAGE;
  if (String(value).startsWith(SUPABASE_URL + "/storage/v1/object/public/menu-photos/")) return value;
  if (/^https?:\/\//i.test(value)) return FALLBACK_IMAGE;
  return SUPABASE_URL + "/storage/v1/object/public/menu-photos/" +
    String(value).split("/").map(encodeURIComponent).join("/");
}

function render() {
  menu.replaceChildren();
  const q = search.value.trim().toLowerCase();
  const rows = products.filter(p =>
    (category.value === "" || p.category === category.value) &&
    [p.name, p.category, p.description].join(" ").toLowerCase().includes(q)
  );
  empty.hidden = rows.length > 0;
  empty.textContent = products.length ? "No matching products." : "No products published yet.";
  const groups = new Map();
  for (const p of rows) {
    if (!groups.has(p.category)) groups.set(p.category, []);
    groups.get(p.category).push(p);
  }
  for (const [groupName, groupProducts] of groups) {
    const group = document.createElement("section");
    group.className = "category-group";
    const title = document.createElement("h3");
    title.className = "category-heading";
    title.textContent = groupName;
    group.append(title);
    const grid = document.createElement("div");
    grid.className = "product-grid";
    for (const p of groupProducts) {
      const card = document.createElement("article");
      const img = document.createElement("img");
      const body = document.createElement("div");
      img.alt = p.name;
      img.loading = "lazy";
      img.src = photoUrl(p.photo_url);
      img.onerror = () => { img.onerror = null; img.src = FALLBACK_IMAGE; };
      const name = document.createElement("h3");
      name.textContent = p.name;
      const badge = document.createElement("span");
      badge.className = "availability " + (availability(p) === "Available" ? "available" : "unavailable");
      badge.textContent = availability(p);
      body.append(name, badge);
      if (p.description) {
        const desc = document.createElement("p");
        desc.textContent = p.description;
        body.append(desc);
      }
      const sizes = Array.isArray(p.sizes) ? p.sizes : [];
      if (!sizes.length) {
        const price = document.createElement("p");
        price.className = "price";
        price.textContent = "Contact for price";
        body.append(price);
      }
      for (const s of sizes) {
        const price = document.createElement("p");
        price.className = "price";
        price.textContent = sizeText(s, p);
        body.append(price);
      }
      card.classList.toggle("sold-out", availability(p) === "Sold out");
      card.append(img, body);
      grid.append(card);
    }
    group.append(grid);
    group.append(grid);
    menu.append(group);
  }
}

function setProducts(rows) {
  const selected = category.value;
  products = rows.map(p => ({ ...p, category: p.category || "Other" }));
  const categories = [...new Set(products.map(p => p.category))].sort();
  category.replaceChildren(new Option("All Categories", ""));
  for (const c of categories) category.add(new Option(c, c));
  category.value = categories.includes(selected) ? selected : "";
  render();
}

search.addEventListener("input", render);
category.addEventListener("change", render);

async function load() {
  if (loading) return;
  loading = true;
  try {
    const endpoint = SUPABASE_URL + "/rest/v1/public_menu";
    const options = { headers: { apikey: SUPABASE_ANON_KEY }, cache: "no-store" };
    let r = await fetch(endpoint + "?select=name,description,category,photo_url,display_unit,sold_out,sizes&order=name.asc", options);
    partialSchema = false;
    if (r.status === 400) {
      r = await fetch(endpoint + "?select=name,description,category,photo_url,sizes&order=name.asc", options);
      partialSchema = true;
    }
    if (!r.ok) throw Error("HTTP " + r.status);
    const rows = await r.json();
    if (!Array.isArray(rows)) throw Error("Invalid response");
    setProducts(rows);
    lastUpdated = new Date();
    statusText.textContent = (partialSchema ? "Live menu (availability details pending)" : "Live menu") + " — last updated " + lastUpdated.toLocaleTimeString("en-MY");
  } catch (e) {
    statusText.textContent = lastUpdated
      ? "Connection unavailable — last updated " + lastUpdated.toLocaleTimeString("en-MY")
      : "Unable to load menu. Please check your connection.";
    if (!lastUpdated) empty.hidden = true;
    console.warn(e);
  } finally {
    loading = false;
  }
}

async function loadHalalLogo() {
  try {
    const r = await fetch(SUPABASE_URL + "/rest/v1/shop_settings?select=value&key=eq.halal_logo_path", {
      headers: { apikey: SUPABASE_ANON_KEY }
    });
    if (!r.ok) return;
    const [row] = await r.json();
    if (!row?.value) return;
    const logo = document.querySelector("#halal-logo");
    logo.alt = "Halal and Muslim-owned shop logo";
    logo.onerror = () => { logo.hidden = true; };
    logo.src = SUPABASE_URL + "/storage/v1/object/public/shop-assets/" +
      String(row.value).split("/").map(encodeURIComponent).join("/");
    logo.hidden = false;
  } catch (_) { }
}

load();
loadHalalLogo();
setInterval(load, 60000);
window.addEventListener("online", load);
window.addEventListener("offline", () => {
  statusText.textContent = lastUpdated
    ? "Offline — last updated " + lastUpdated.toLocaleTimeString("en-MY")
    : "Offline — connect to the internet to view the menu.";
});