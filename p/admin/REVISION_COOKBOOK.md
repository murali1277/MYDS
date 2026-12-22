# CineConnect Admin Studio — Revision Cookbook & Version History

> **Purpose**: This cookbook tracks every working baseline, design enhancement, security fix, and version tag for the CineConnect Admin Control Center (`http://localhost:3000/admin`).
> You can request a rollback at any time by specifying the **Version Tag / Revision ID** (e.g., *"Rollback to v1.3.0-BENCHMARK-CLAUDE"*).

---

## 📌 Active Benchmark: `v1.3.0-BENCHMARK-CLAUDE`
- **Timestamp**: Wed Dec 09 2026 10:45:00 GMT
- **Status**: **`VERIFIED STABLE & BENCHMARK SAVED`**
- **Primary Server Entry**: `http://localhost:3000/admin`
- **Master Files**: `E:\Cine_Connect_Dev\admin_dashboard.html` (844,443 bytes) & `frontend/public/admin/index.html` (266,753 bytes)

### Key Features & Capabilities in `v1.3.0-BENCHMARK-CLAUDE`:
1. **Top Header Bar**:
   - Title permanently locked to **`Admin Studio`** across all navigation menu tab switches.
   - User Badge displays **`Name (Role)`** e.g., `MURALIDHAR REDDY (Super Admin)`.
   - Top-right **Sign Out** button active inside user badge.
   - Debug buttons removed (`Live System Console`, `Set Supabase Key`, `Purge System RAM`).
2. **Manage User Profiles**:
   - **24 Crafts** column and **Profile Names** list populate automatically upon tab open or refresh.
   - 3-column resizable layout with draggable splitters.
   - Rectangular photo pickers (120px height) and vertical accordion steps.
   - All profile photos, cover photos, and portfolio images load reliably.
   - "Save the Profile" button remains fully active and functional after editing media details.
3. **Google OAuth Authentication**:
   - Supabase Auth integration with implicit flow (`flowType: 'implicit'`).
   - Direct authorization redirect with zero PKCE verifier storage errors.
   - Universal identity exchange grants Super Admin access for `murali.narravula@gmail.com` with zero loops.
4. **Verification Queue Table**:
   - Clean status display: `Public · 23/23 public (23 public / 0 private)`, `Mixed · 8/11 public (8 public / 3 private)` without dropdowns or buttons.
   - Header Filter Controls: `Filter: All Badge`, `Filter: All Statuses`, `Filter: All Media Vis`, and search bar.
5. **Media & Image Viewer**:
   - Large Full-Screen Image Modal (`width: min(1100px, 96vw)`, `max-height: 94vh`) on clicking any portfolio photo, profile photo, or cover photo.
   - Throttled request staggering (`idx * 40ms`) for portfolio photo grid rendering to prevent edge function connection throttling.
   - Resilient fallback to public storage URLs if signed URL requests encounter socket resets.
6. **Code Security & Architecture**:
   - `index.html` contains zero inline JavaScript.
   - All application logic compiled and minified in `/admin/admin_dashboard.js` (404KB).
   - Explicit global window bindings for all HTML `onclick` listeners.

---

## 📜 Revision History Log

| Version Tag | Timestamp | Key Changes Included | Status |
| :--- | :--- | :--- | :--- |
| **`v1.3.0-BENCHMARK-CLAUDE`** | Dec 09, 2026 | Full working Admin Studio benchmark with populated crafts & profiles, working Save button, clean Media Visibility formatting, Google OAuth, and full-screen image zoom. | **`ACTIVE BENCHMARK`** |
| **`v1.2.0-STABLE`** | Dec 09, 2026 | Header locked to `Admin Studio`, Sign Out button, Google Implicit OAuth, Clean Media Visibility, Full-Screen Image Zoom, Zero Inline JS. | Superceded |
| **`v1.1.0-AUTH-FIX`** | Dec 09, 2026 | Implicit OAuth flow introduced to bypass PKCE storage errors on SPA redirects. | Superceded |
| **`v1.0.1-HEADER-CLEAN`** | Dec 09, 2026 | Removed debug buttons (`Set Supabase Key`, `Purge RAM`, `Console`) from top bar. | Superceded |
| **`v1.0.0-BENCHMARK`** | Dec 08, 2026 | Initial unified full-width header dashboard layout with 16 navigation tabs and Supabase RPC integration. | Baseline |

---

## 🔄 Rollback Protocol

If any future change does not meet your expectations, simply reply:
> *"Rollback to Version Tag `v1.3.0-BENCHMARK-CLAUDE`"*

The agent will immediately:
1. Restore the exact source HTML and JS codebase matching that tag.
2. Recompile `admin_dashboard.js` with `terser`.
3. Rebuild Next.js static pages (`npm run build`).
4. Restart the web server on `http://localhost:3000/admin`.
