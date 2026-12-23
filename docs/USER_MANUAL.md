# Mawar Cake House App: User Manual

Version: Draft for M4 (`v1.0.0` preparation)
Team: Ventora (G01 T03), UNIMAS TMA3084

---

## 1. Signing In (Staff, Admin, Owner)
1. Open **Mawar Cake House** on Android or Chrome.
2. Enter your assigned **username** (lowercase letters, numbers, or `_`; no email needed) and **password**.
3. Tap **Sign in**.
   - If your account is inactive, the app signs you out and blocks access until the owner reactivates it.
   - Use the **Sign out** icon in the top bar when switching shifts.

## 2. Staff Screens

### 2.1 Order Tab (FR-01, FR-03, FR-04, FR-05)
- View current cake orders and tap **+** to record a new order (customer details, allergy check, flavour/size, pickup date, and 30% deposit / payment method).
- *(Update with final order status / ready-message screenshots after M3 feature freeze.)*

### 2.2 Menu Tab (FR-06, FR-07)
- View menu items and update stock or availability.
- *(Update with final availability toggle and QR menu notes after M3 feature freeze.)*

### 2.3 Reply Tab: AI Reply Assistant (FR-AI-01, FR-20)
Use this tab to draft replies to customer WhatsApp or Instagram messages:
1. Paste the customer's message into **Customer's message**.
2. Choose **English** or **Malay** reply language.
3. Tap **Draft reply**.
   - The app sends the question (with currency amounts, deposits, balances, Malaysian phone numbers, and self-introduced customer names removed) and current menu availability (no prices) to the server.
   - Sold-out items are marked unavailable so the AI does not offer them.
4. Read and edit the text under **Draft: check and edit before sending**. Nothing is ever sent automatically.
5. Tap **Approve and copy** to copy the reply to your clipboard and log the approval. Paste it into WhatsApp or Instagram.

#### When the AI is Unavailable or Daily Cap is Reached
- The shop shares **100 AI drafts per day** (resets at midnight Malaysia time).
- If the AI is offline, slow (> 10 seconds), unauthorized, or the 100-draft cap is reached, the app shows a specific notice and the **reply templates** (built-in fallback templates if the database is unreachable).
- Tap any template card to load it into the reply editor, adjust if needed, and tap **Approve and copy**.
- Tap **Browse reply templates** anytime to view templates by category (`Unassigned` by default). Owner and Admin accounts manage categories and templates under the **Admin** tab (**Reply Templates**); Staff accounts can view and use them only.

### 2.4 Flagging Complaints (FR-AI-02)
- Messages with complaint words (English or Malay, such as *spoiled*, *refund*, *late*, *rosak*, *basi*, *aduan*) are automatically sent to the owner's **Complaints** tab with **no AI reply**.
- You can also tap **Mark as complaint** manually for any message.
- If saving fails due to a poor connection, the message stays on screen with a **Retry** button so it is not lost or sent to the AI.

## 3. Owner and Admin Screens

### 3.1 Complaints Tab (FR-AI-02)
- Only **Owner** and **Admin** accounts can view the **Complaints** tab (staff can only submit complaints).
- A badge on the tab shows the count of **New** complaints.
- Use the filter chips (**All**, **New**, **Handled**) and the **Refresh** button to review complaints. Each card shows:
  - Status (`New` or `Handled`)
  - Who flagged it (`Flagged by AI` or `Flagged by <staff name>`) and timestamp
  - Original customer message
- Tap **Mark handled** once resolved (records `Handled at` timestamp).

### 3.2 Admin Tab: Staff Accounts, Enquiries & Activity Log (FR-11, FR-12, FR-17)
- Register new staff accounts (minimum 8-character password; duplicate usernames are blocked), change roles (`staff` / `admin`), activate or deactivate accounts (with owner confirmation), and reset staff passwords (owner only).
- **Enquiries (`FR-17`):** Log customer enquiries (`ENQ-YYYY-MM-XXXX`, optional order link), mark open enquiries resolved, assign to staff (owner/admin), reopen resolved enquiries (owner/admin only), and review communication history filtered by channel (`AI`, `Template`, `WhatsApp`), date, and staff. Only the **Owner** can soft-delete history entries to the 30-day Trash or restore them.
- *(Add Activity Log steps once `FR-12` UI is merged.)*

## 4. Public QR Menu (Customer Browser View)
- The public QR menu is a read-only, no-login page backed by the Supabase `public_menu` view (`GET https://<project>.supabase.co/rest/v1/public_menu?select=*`).
- Only safe customer-facing columns are exposed (product details and sizes from `product_sizes`). Halal certification is shown as one shop-wide halal image on the menu, not a per-item label.
- Items with zero stock remain visible on the QR menu labelled **Out of Stock** (`FR-07`) until an item is deactivated.
- *(Add the final printed QR image / hosted page URL before client handover.)*
