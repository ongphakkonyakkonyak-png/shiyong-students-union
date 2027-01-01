# Shiyong Students' Union — Website and Student Portal

This project contains the SSU website and a private student-management portal frontend, with a Supabase/PostgreSQL security foundation. It is a development project; it is not yet configured or deployed as a live service.

## Website sections

- Home and Shiyong village profile.
- Konyak heritage, community values, landscape and livelihoods.
- Student membership information for School, Secondary, Higher Secondary, College, University and Alumni categories.
- Aggregate student statistics.
- Official notice board area (currently shows an empty state until verified notices are supplied).
- Executive Committee directory layout with clearly marked unconfirmed role slots; no names or term dates are fabricated.
- Student contribution and community initiative themes.
- Contact composer for the Students' Union President.

## Student portal features

- Email/password and Google sign-in interface, plus password recovery.
- Student register for members from Class 6 through university, with a separate Alumni category.
- Student ID, name, gender, education category, class/year/batch, institution, academic session, optional email/contact and membership status.
- Search and class/year/category grouping.
- Excel (.xlsx/.xls) and CSV import; Excel, CSV and JSON student-record backup export (JSON backup is limited to records the signed-in user is authorized to view). Excel support uses SheetJS from a CDN and requires an internet connection. Excel export includes an all-students sheet and separate class/year groups.
- Aggregate counts for all six education categories, plus a private totals dashboard grouped by gender, class/year/batch and institution.
- Permission requests for view, add, edit, delete and export.
- Joint approval by the President and General Secretary.
- Audit log foundation for student-record changes and access approvals.

## Project structure

```text
ssu_portal_project/
├── index.html
├── supabase-config.js
├── README.md
├── CONTENT_NOTES.md
├── .gitignore
├── assets/
│   ├── README.md
│   ├── favicon.svg
│   └── shiyong-hero.svg
└── supabase/
    └── schema.sql
```

## Local development

1. Open this folder in Visual Studio Code.
2. Use the VS Code Live Server extension or another local HTTP server. Do not open `index.html` through a `file://` URL.
3. The public website shell can be reviewed before Supabase is configured. Sign-in and database-backed portal features require a Supabase project.
4. Configure `supabase-config.js` with the Supabase Project URL and browser-safe anon/publishable key. Add the President's official email only when it has been confirmed.
5. If upgrading an existing database, apply the new gender-column migration statement in `supabase/schema.sql` after reviewing it and backing up the database. Existing records may have `gender` as null until corrected; new registrations require a gender selection.
6. Never put a Supabase `service_role` key or any private secret in browser-side files.

## Deployment

See [DEPLOYMENT.md](DEPLOYMENT.md) for the complete Supabase setup, secure President/General Secretary bootstrap, local testing checklist, Netlify deployment steps, redirect configuration, backup guidance and launch checks.

## Supabase setup (for a later stage)

1. Create a Supabase project and back up any existing database before changing it.
2. Review `supabase/schema.sql` carefully before applying it, especially if an existing database has dependent views or policies.
3. Enable Email and Google providers in Supabase Authentication. Google sign-in requires OAuth credentials and correct redirect URLs.
4. Create the President and General Secretary accounts. Bootstrap their profiles using their real Supabase Auth UUIDs; do not guess or share those IDs.
5. Test with separate ordinary-member, President, General Secretary and approved-executive accounts. Confirm database Row Level Security (RLS) denies every unauthorized operation.

Example office-holder bootstrap SQL (replace both UUIDs and names with confirmed details):

```sql
insert into public.profiles (id, full_name, role, is_active)
values
  ('PRESIDENT_AUTH_UUID', 'President', 'president', true),
  ('GENERAL_SECRETARY_AUTH_UUID', 'General Secretary', 'general_secretary', true)
on conflict (id) do update set
  full_name = excluded.full_name,
  role = excluded.role,
  is_active = true;
```

## Important implementation notes

- Student identities and contact information must remain private. Hiding a control in the interface is not a security boundary; RLS must enforce access in the database.
- The President email form uses `mailto:`. It opens the visitor's configured email application and does not send mail from the website itself.
- The hero illustration is an original stylised SVG, not a documentary photograph of Shiyong. Replace it only with a photograph the Union has permission to publish.
- No foundation year, current office-bearer names, official email address, event dates or current notices have been invented. Add those only after the Union confirms them.
- The historical population, household and literacy figures in the supplied profile need verification against the original Census tables before formal publication.
- Configure HTTPS, backups, monitoring, privacy/retention rules and restore testing before any production launch.

## Suggested next development tasks

1. Confirm official SSU name styling, logo/emblem and any approved photographs.
2. Supply current executive names and the official President contact email.
3. Supply verified notices, programme dates and activity reports.
4. Review all village-history and census statements with an authorized local source.
5. Complete backend authorization tests before importing real student records.
