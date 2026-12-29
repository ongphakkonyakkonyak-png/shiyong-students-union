# Shiyong Students' Union — Secure Website and Student Portal

This project contains the SSU website frontend, Supabase authentication integration, and PostgreSQL row-level security foundation.

## Included

- `index.html` — responsive SSU website, sign-in screen, private student portal, executive access request/approval UI, and motion effects.
- `supabase-config.js` — browser-safe Supabase Project URL and anon/publishable key placeholders.
- `supabase/schema.sql` — database tables, row-level security, joint President/General Secretary approval function, audit trigger, and aggregate statistics view.
- Excel/CSV register import and export (Excel `.xlsx` requires the SheetJS CDN library).
- Student categories: School, Secondary, Higher Secondary, College, University, and Alumni; optional student email and contact number.
- Email-to-President message composer (opens the user’s configured email application).

## Access rules

- A user must sign in before using the website. Supported sign-in methods are email/password and Google OAuth.
- Newly registered accounts receive the ordinary `student` role. They cannot view student records.
- The President and General Secretary can view the register and approve executive access.
- An executive can view records only when the President and General Secretary have both approved the account and the `can_view_students` permission has been granted. Add/edit/delete/export permissions are checked separately by database row-level security.
- The website UI is not the security boundary. Supabase RLS enforces access at the database.

## Required setup before sign-in works

1. Create a Supabase project.
2. Open `supabase-config.js` and replace `YOUR_SUPABASE_PROJECT_URL` and `YOUR_SUPABASE_ANON_OR_PUBLISHABLE_KEY` with the Project URL and browser-safe anon/publishable key from Supabase Project Settings → API. **Never use the `service_role` key in this file.**
3. In the Supabase SQL Editor, run the complete `supabase/schema.sql` file. If you already ran an earlier SSU schema, this updated script includes migration statements for the additional categories and optional contact fields; review and back up existing records before applying it.
4. In Supabase Authentication → Providers, enable Email and Google. For Google, configure the OAuth client in Google Cloud and add the Supabase callback URL supplied by Supabase. Add your local and production website URLs to Supabase Auth URL Configuration (Site URL and Redirect URLs).
5. Create accounts for the President and General Secretary using the sign-in page. Verify their emails if email confirmation is enabled.
6. In the Supabase SQL Editor, bootstrap their profile rows with their actual Auth user UUIDs. Replace the placeholders below and run as the project owner:

   ```sql
   insert into public.profiles (id, full_name, role, is_active)
   values
     ('PRESIDENT_AUTH_UUID', 'President', 'president', true),
     ('GENERAL_SECRETARY_AUTH_UUID', 'General Secretary', 'general_secretary', true)
   on conflict (id) do update set
     full_name = excluded.full_name, role = excluded.role, is_active = true;
   ```

7. Open the website through a local web server (for example VS Code Live Server). Do not use `file://` because OAuth redirects and module loading need an HTTP origin.
8. Test using separate accounts: ordinary student, President, General Secretary, and an approved executive. Confirm ordinary students cannot read `student_records` even if they manipulate the browser UI.

## Executive approval workflow

An authenticated user can request executive access from the account bar. The request initially asks only for student-record viewing. The President and General Secretary must each approve the request from their own account. The SQL function grants the requested permission only after both distinct approvals. The initial request UI intentionally does not let a requester grant themselves edit/delete/export permissions. Those permissions must be assigned through a controlled administrative workflow before production use.

## Important security and production notes

- This project is an integration-ready frontend and SQL foundation, not a hosted production service. Authentication will not work until the Supabase project URL/key and provider configuration are supplied.
- The existing schema gives President and General Secretary full student-record access. Selected executives receive only explicitly granted permissions.
- Never publish the Supabase `service_role` key or place it in frontend code.
- Before using real student data, independently test RLS, configure backups, review privacy/retention requirements, use HTTPS, and complete account rejection/revocation and permission-management workflows.
- The login gate supports email/password and Google OAuth. The private portal is protected by authenticated identity plus server-side role/permission checks; it does not use a shared hard-coded portal password, which would be unsafe.
- Motion effects respect the operating system's reduced-motion accessibility preference.

## Student register

Use the single student registration form for every member. After saving, records are automatically grouped into separate expandable lists by education category and the exact Class / Year / Batch value (for example, School · Class 6, School · Class 7, Secondary · Class 9, College · 1st Year, or Alumni · Graduated 2024). The Excel export creates an “All Students” worksheet plus a separate worksheet for each class/year/batch group. The database retains one secure student record per person; class-wise lists are generated from the saved category and class/year fields, so the same student is not duplicated across separate tables.
 spreadsheet workflow

The register supports School, Secondary, Higher Secondary, College, University and Alumni categories. Authorized users with add permission can import `.xlsx`, `.xls` or `.csv` files. Authorized users with export permission can download an Excel workbook (`.xlsx`) or CSV. Use the first worksheet and the column headings shown in the exported template: Student ID, Full Name, Education Category, Class / Year / Batch, Institution, Academic Session, Student Email, Contact Number, Membership Status. Review the import summary; rows with missing names or unsupported categories are skipped. Do not store unnecessary sensitive information.

The President email composer requires `presidentEmail` to be configured in `supabase-config.js`. It uses `mailto:` and therefore relies on the sender having an email application/account configured. For server-delivered email, a separate authenticated email service and server-side function must be deployed.
