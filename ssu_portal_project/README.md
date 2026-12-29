# Shiyong Students' Union — Website and Student Records Portal

This repository contains the SSU public website and the frontend integration plus Supabase/PostgreSQL security foundation for the private student register.

## Features included

- Responsive SSU website with About, Students, Values, Notices, Activities and Contact sections.
- One common student registration form for every education category.
- Six categories: School, Secondary, Higher Secondary, College, University and Alumni.
- Automatic class/year/batch grouping. For example, School · Class 6 and School · Class 7 appear as separate expandable lists; College · 1st Year and Alumni · Graduated 2025 are separate groups.
- Student fields: student ID, full name, category, class/year/batch, institution, academic session, optional email, optional contact number and membership status.
- Excel (.xlsx/.xls) and CSV import, plus Excel and CSV export. Excel import/export uses SheetJS from a CDN and needs internet access.
- Excel export includes an All Students worksheet and separate worksheets for each category/class/year/batch group.
- Aggregate statistics for total registered, School, Secondary, Higher Secondary, College, University and Alumni.
- President email composer. It opens the user's configured email application using mailto; it does not send mail from the website server.
- Email/password and Google sign-in UI, password reset, executive access requests and audit-log UI.

## Repository files

- `index.html` — website and student portal frontend.
- `supabase-config.js` — browser-safe Supabase Project URL, anon/publishable key and President email placeholders.
- `supabase/schema.sql` — database schema, migration statements, row-level security policies, joint approval function, audit trigger and aggregate statistics view.

## Governance and access rules

- A user must sign in to access the website.
- New accounts receive the ordinary student role and cannot read individual student records.
- The President and General Secretary have full student-record permissions.
- Executive access requires approval from both the President and General Secretary.
- Executive record permissions are separate: view, add, edit, delete and export.
- Signed-in ordinary accounts may see aggregate counts only; individual records remain protected by Supabase row-level security (RLS).
- The database is the security boundary. Hiding a button in the browser is not sufficient.

## Supabase setup required before the portal can work

1. Create a Supabase project.
2. In `supabase-config.js`, replace `YOUR_SUPABASE_PROJECT_URL` and `YOUR_SUPABASE_ANON_OR_PUBLISHABLE_KEY` with the Project URL and browser-safe anon/publishable key from Supabase Project Settings → API. Never put the `service_role` key in browser code.
3. Back up any existing student records before running the updated `supabase/schema.sql`. The script adds the six education categories and contact fields and recreates the aggregate statistics view. Review the SQL and run it in Supabase SQL Editor.
4. Enable Email and Google providers in Supabase Authentication. Configure Google OAuth in Google Cloud and add the Supabase callback URL. Add local and production website URLs to Supabase Auth URL Configuration.
5. Create the President and General Secretary accounts through the website. Verify their email addresses if email confirmation is enabled.
6. In Supabase SQL Editor, bootstrap their profiles with their actual Auth UUIDs (replace both placeholders):
   ```sql
   insert into public.profiles (id, full_name, role, is_active)
   values
     ('PRESIDENT_AUTH_UUID', 'President', 'president', true),
     ('GENERAL_SECRETARY_AUTH_UUID', 'General Secretary', 'general_secretary', true)
   on conflict (id) do update set
     full_name = excluded.full_name, role = excluded.role, is_active = true;
   ```
7. Open the site through a local web server such as VS Code Live Server, not with a `file://` URL.
8. Test with separate student, President, General Secretary and approved-executive accounts. Confirm the student role cannot query `student_records`.

## Important production limitations

- This is integration-ready source code, not a deployed/verified production service. Authentication and database functions remain inactive until Supabase configuration and provider setup are completed.
- The executive request UI currently requests view access. The SQL function applies the exact requested permission set only after both office holders approve. Additional add/edit/delete/export grants need an authorized permission-management workflow before granting those permissions to executives.
- The President email composer relies on a configured email address and the visitor's email application. True server-side email delivery needs an authenticated email provider integration and server-side secret storage.
- Before entering real student information, test all RLS policies, review data privacy and retention, configure backups, and test restore procedures.
- Use HTTPS for production. Never expose the Supabase service-role key.
