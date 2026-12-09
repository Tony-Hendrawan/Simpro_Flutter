You are redesigning the UI of "SIMPRO Mobile" (Flutter project `Simpro_Flutter`), a construction project management app for CV. Arthamas Graha. Goal: make the app look simpler, cleaner, and modern (in the style of Linear, Stripe, or modern fintech apps), while keeping every feature, route, role permission, and data flow exactly as it is today.

## 0. Read first
- Read `DESIGN.md` in the project root. It is the source of truth for color tokens, typography scale, radius, spacing, the page inventory, and the component list.
- Scan `lib/` to map the current theme (AppColors / ThemeData), shared widgets, and every page listed in DESIGN.md section 4.
- Before changing any code, write a short plan: which files change, which shared components change, and the order of work. Wait for my approval only if you find a conflict with the rules below. Otherwise proceed.

## 1. Non-negotiable constraints
- Do NOT change business logic, API calls, state management, models, navigation routes, or role-based visibility. This is a visual and layout redesign only.
- Keep all Bahasa Indonesia labels unless a label is clearly redundant. Keep the menu items and the 4-tab bottom navigation (Beranda, Modul, Notifikasi, Profil).
- Keep the Rupiah format (Rp) and tabular numbers for nominal values and percentages.
- Keep support for offline sync banner, photo upload (20 MB limit with preview), PDF preview, and the "Lihat" action with an eye icon.
- Every interactive target must be at least 48x48 dp.
- Remove all `BackdropFilter` blur and decorative background images or patterns.

## 2. New visual direction
Apply these changes across the whole app:

Color
- Background: #F8FAFC, with no pattern or image.
- Surface: #FFFFFF. Cards use a 1px #E2E8F0 border and no heavy shadow (at most 0 2px 8px rgba(15,23,42,0.04)).
- ONE accent color: #1D4ED8. Use its soft tint #EFF6FF only for selected states and small highlights.
- Status colors stay as in DESIGN.md (success, warning, danger) and are used only for status pills and dots, never for large decorative areas.
- The hero/summary card on the dashboard becomes a white surface with a clear hierarchy (small muted label, large ink number). Do not use a dark blue block and do not use decorative background icons.

Typography
- Plus Jakarta Sans via google_fonts. Keep the scale from DESIGN.md but increase contrast between levels: page titles 22px w700, KPI numbers 28px w700, section titles 15px w600, metadata 12px w500 in #64748B.
- Use sentence case for role labels, e.g. "Owner" not "owner".

Icons
- Use a single icon style (Material Symbols Rounded or Lucide, outlined weight 400) in one color: #475569 by default, #1D4ED8 when active.
- Remove the multicolored tinted icon tiles on the "Halaman & Layanan" grid. Use plain icons on a white surface, or at most one neutral #F1F5F9 tile per icon.

Layout and spacing
- Screen padding 20px horizontal. Gap between cards 12px. Gap between sections 24px.
- Reduce the number of cards per screen. Prefer list rows with dividers (border-bottom #E2E8F0) over multiple stacked cards when the content is a list.
- Use one primary action per screen. Secondary actions go in an overflow menu or a text button.
- Section headers: title on the left, "Lihat semua" text button on the right, no background chip.

Components
- Buttons: height 48px, radius 12px. Primary = filled #1D4ED8. Secondary = white with 1px border. Destructive = text button in #E11D48, or an outlined red button only in the approval flow.
- Inputs: height 52px, radius 12px, 1px #E2E8F0 border, focus border #1D4ED8 (1.5px), no filled background.
- Chips and filter pills: height 36px, pill shape. Selected = #EFF6FF background with #1D4ED8 text. Unselected = white with border.
- Status badges: small pill with a colored dot plus text, not a filled block. Example: a green dot with "Disetujui" in #059669 on a #ECFDF5 background.
- Bottom sheets: 24px top radius, a drag handle, a clear title, and a single full-width primary button at the bottom.
- Bottom navigation: keep the docked full-width bar with 22px top radius, but make it flatter. Remove the sliding top accent bar. Use a soft #EFF6FF pill behind the active icon and label. Keep the red notification badge.
- Dialogs for success and failure: simple centered sheet with an icon (check or cross), one title, one line of text, and one button.
- Empty states: a single outlined icon, one short line of text, and an optional button. No illustrations.
- Loading: skeleton placeholders in #F1F5F9 instead of spinners wherever a list loads.

## 3. Screen-by-screen changes
Apply the new system to every page in DESIGN.md section 4. Priority order:

1. Welcome & Login: centered logo, no decorative background, two inputs, one full-width "Masuk" button.
2. Beranda: greeting ("Selamat pagi, {name}") with a role label and date below. Replace the dark hero with a white KPI row: 2 or 3 big numbers max, with a thin progress bar if relevant. Keep "Monitoring Ringkas" as a horizontal scroll of small cards. Keep "Aktivitas Sistem" as a list with filter chips (Semua, Operasional, Akses & Sistem). Hide the IP address unless the user is Admin Sistem, as today.
3. Modul: simple grid, 4 columns on phones, icon in a neutral tile, label below in 12px. Group headers: Operasional & Proyek, Logistik & Aset, Keuangan & Dokumen, Administrasi. Show only modules allowed for the current role.
4. Notifikasi: segmented control (Semua / Belum Dibaca), "Tandai semua dibaca" as a text button on the right, list rows with a small blue dot for unread items.
5. Profil: header with an initial avatar (neutral #EFF6FF background, #1D4ED8 text), name, email, role pill. Then a simple list of settings rows (sync status, ubah kata sandi, pengaturan) with chevrons, and a text-style "Keluar" button at the bottom in #E11D48.
6. Projects, Clients, Surveys, Survey Approvals, Progress Report, Progress History, Materials, Material Requests, Equipments, Finance, Invoices, Documents, PDF Preview, Reports Export, User Management, System Settings: apply the list-row pattern, the new chips, the new buttons, and the new empty states.
7. Forms (Survey Submission, Progress Report, Add/Edit Project, Add/Edit Client, Add/Edit User): one column, labels above inputs, 16px vertical spacing between fields, sticky bottom primary button.

## 4. Process
- Start with the theme and shared widgets (colors, text styles, buttons, inputs, chips, badges, cards, bottom nav, bottom sheet). Make these changes first so every page inherits them.
- Then update pages in the priority order above.
- After each group, run the app or `flutter analyze` and fix errors. Do not leave unused imports or dead code.
- Update `DESIGN.md` at the end so it reflects the new tokens and components. Add a "Changelog Redesign v2" section that lists what changed.
- Do not add new packages unless strictly needed. If you add one, explain why.

## 5. Acceptance criteria
- No gradients, no blur, no background images.
- At most one accent color (#1D4ED8) plus status colors.
- Every page uses the same card, button, input, chip, and badge components. No one-off styles.
- All routes, forms, and role-based visibility still work exactly as before.
- Text is readable at 390x844 without horizontal overflow.
- Final report: list of changed files, list of new or removed components, and any place where the existing code made it impossible to follow the spec, with a suggested fix.


## 6. Changelog Redesign v2
- **Pondasi Theme & Komponen Bersama (`main.dart`, `app_components.dart`, `modern_form_widgets.dart`):**
  - Menggunakan font lokal `PlusJakartaSans` (weight 400–800) yang sudah dibundel di `assets/fonts/` tanpa menambah dependency `google_fonts` (tetap 100% *offline-first*).
  - Menambahkan token `AppColors.iconDefault` (`#475569`), `AppColors.tileNeutral` (`#F1F5F9`), `AppTextStyles` (`pageTitle` `22px w700`, `kpiNumber` `28px w700` *tabular numbers*, `sectionTitle` `15px w600`, `body` `14px w500`, `metadata` `12px w500`), serta helper `formatRoleSentenceCase`.
  - Menambahkan komponen bersama standar v2: `AppStatusBadge` (*dot + text pill*), `AppSectionHeader` (judul kiri + text button tanpa chip), `AppFilterChip` (`36px` pill), `AppSurfaceCard`, `AppPrimaryButton` (`48px`, radius `12px`), `AppSecondaryButton`, `AppEmptyState`, `AppBottomSheetShell` (`24px` top radius), dan `AppLoadingSkeleton` (`#F1F5F9` list row placeholders).
  - Input form (`appModernInputDecoration`) disederhanakan: radius `12px`, tinggi efektif `52px`, tanpa fill background, border `1px #E2E8F0`, fokus `1.5px #1D4ED8`.
- **Navigasi Bawah (`dashboard_bottom_nav.dart`):**
  - Tetap *docked full-width* dengan radius atas `22px` dan badge merah notifikasi, namun lebih *flat*: garis indikator atas dihapus, cukup kapsul lembut `#EFF6FF` yang meluncur halus di belakang ikon & label aktif.
- **Pembersihan Total Visual Clutter (0 `BackdropFilter`, 0 `LinearGradient`, 0 `RadialGradient`, 0 Backdrop Dekoratif):**
  - Welcome & Login (`authentication_page.dart`, `login_form.dart`): latar polos `#F8FAFC`, logo perusahaan di tengah, input standar `52px`, tombol solid `#1D4ED8`.
  - Beranda & Modul (`dashboard_page.dart`, `dashboard_role_sections.dart`, `dashboard_widgets.dart`): menghapus gambar latar & lingkaran dekoratif; hero card diubah ke **kartu KPI putih bersih** (`#FFFFFF`, `1px #E2E8F0`); grid *Halaman & Layanan* dan *Direktori Modul* memakai tile netral `#F1F5F9` dengan ikon seragam `#475569`; label peran diformat *sentence case*.
  - Notifikasi, Profil, Proyek, Progres, Survei, Klien, Dokumen, dan Invoice: menghapus seluruh `BackdropFilter`, `LinearGradient`, `RadialGradient`, dan gambar latar dekoratif (`progress_modern_chrome.dart`, `projects_page.dart`, `notifications_body.dart`, `profile_page.dart`, `documents_page.dart`, `invoices_page.dart`).
