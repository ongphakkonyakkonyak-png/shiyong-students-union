# SSU launch and deployment guide

This guide deploys the static website and connects its private student portal to Supabase. Complete the security setup and tests before entering real student information.

## 1. Included features

- Public Shiyong Students' Union website.
- Email/password and Google sign-in UI, plus password reset.
- Private student register with search, edit, delete, and Excel/CSV import.
- Totals grouped by gender, education category/class/year, and institution.
- Excel, CSV and JSON export, subject to the signed-in account's export permission.
- Supabase Row Level Security (RLS), separate permissions, two-office-holder approval, and database audit log.

The JSON/Excel/CSV downloads contain records currently loaded for that authorized account. They are not a full Supabase database backup.

## 2. Prepare Supabase

1. Sign in to https://supabase.com and open the SSU project.
2. Open Project Settings → API (or API Keys) and copy the Project URL and browser-safe publishable key (sb_publishable_...) or legacy anon key. Never use a service_role or secret key in the website.
3. Open SQL Editor → New query. Back up any existing database first. For a new empty project, review and run supabase/schema.sql from this project. If this is an existing project, do not blindly rerun the whole file: review its drop-view and constraint changes and apply a reviewed migration with a database backup.
4. In Authentication → URL Configuration, set the production website URL as the Site URL after deployment. Add the exact local development URL and production URL under Redirect URLs. Example local URL: http://127.0.0.1:5500/ssu_portal_project/index.html. Use the exact URL shown by your local server.
5. In Authentication → Sign In / Providers, enable Email. Decide whether email confirmation is required; if enabled, configure SMTP/delivery and test verification and password-reset messages.
6. If using Google login, configure Google OAuth credentials in Google Cloud Console. Add the exact Supabase callback URL shown by Supabase to Google's Authorized redirect URIs. Add your website URLs to Supabase Redirect URLs. A Google Client ID is created in Google Cloud; it is not the Supabase publishable key.

## 3. Configure the website

Edit ssu_portal_project/supabase-config.js locally:

    window.SSU_SUPABASE_CONFIG = {
      url: "https://YOUR_PROJECT_REF.supabase.co",
      anonKey: "sb_publishable_YOUR_PUBLIC_KEY",
      presidentEmail: ""
    };

Use the actual Project URL and publishable/anon key. Keep the URL as the project root; do not append /rest/v1 or /auth/v1. The President email is optional and must be an officially confirmed address. Do not paste secrets into source control, screenshots, or chat. The publishable/anon key is intended for browser use; database RLS is what protects data.

## 4. Bootstrap the President and General Secretary

1. Create both office-holder accounts through the website's sign-up flow using their real, controlled email addresses.
2. Verify each email if confirmation is enabled, then sign in once so Supabase creates each profile row.
3. In Supabase Authentication → Users, copy each account's UUID. Confirm the identity with the office holders before granting authority.
4. In SQL Editor, run the following only after replacing both UUID placeholders and confirming the names. Do not use example or guessed IDs.

    update public.profiles
    set full_name = 'CONFIRMED PRESIDENT NAME',
        role = 'president',
        is_active = true,
        can_view_students = true,
        can_add_students = true,
        can_edit_students = true,
        can_delete_students = true,
        can_export_students = true,
        updated_at = now()
    where id = 'PRESIDENT_AUTH_USER_UUID';

    update public.profiles
    set full_name = 'CONFIRMED GENERAL SECRETARY NAME',
        role = 'general_secretary',
        is_active = true,
        can_view_students = true,
        can_add_students = true,
        can_edit_students = true,
        can_delete_students = true,
        can_export_students = true,
        updated_at = now()
    where id = 'GENERAL_SECRETARY_AUTH_USER_UUID';

5. Check that each UPDATE affected exactly one row. If either affects zero rows, stop and verify the Auth UUID and profile row. Keep these accounts secure and enable MFA in Supabase where available.

President and General Secretary are the two approval roles. A new sign-up receives ordinary member access, not executive privileges. An executive's requested permissions are granted only after both distinct office holders approve. Do not grant roles by editing browser code or trusting a Google account.

## 5. Local test before launch

1. Open ssu_portal_project in VS Code.
2. Run the folder with Live Server (or another local HTTP server); do not use a file:// URL.
3. Sign in as President and General Secretary and verify their role labels.
4. Create a separate ordinary test account. Confirm it cannot view individual records or use add/edit/delete/export functions.
5. From the ordinary test account, submit an executive access request. Approve once as President and confirm permissions are still pending. Approve as the General Secretary account and confirm requested permissions are then active.
6. Test each permission separately, including denial of unauthorized database operations. Test sign-out, password reset, email verification, and Google sign-in if enabled.
7. Create clearly fictional test records. Test duplicate Student IDs, search, edit, delete, CSV import, XLSX import, CSV/XLSX export, JSON export, and all totals. Confirm totals update after add/edit/delete/import.
8. Test on a phone and desktop. Remove fictional test records before launch.

Do not use real student records until access tests, data-retention rules, consent/notice wording, and backup/restore procedures have been approved by SSU.

## 6. Deploy on Netlify (static hosting)

The repository includes netlify.toml with the publish directory set to ssu_portal_project; no build command is needed.

1. Push the project to GitHub. Ensure ssu_portal_project/supabase-config.js contains only the public Project URL and publishable/anon key, or keep it as placeholders and configure it safely before publishing. Never commit a Supabase secret/service_role key.
2. Sign in to https://app.netlify.com and choose Add new site → Import an existing project.
3. Connect GitHub and select ongphakkonyakkonyak-png/shiyong-students-union.
4. Confirm the publish directory is ssu_portal_project and there is no build command. Deploy.
5. Open the assigned HTTPS URL and test sign-in and the portal.
6. Add the final HTTPS domain to Supabase Authentication → URL Configuration (Site URL and Redirect URLs). Redeploy if you changed a committed config file.
7. If using a custom domain, configure it in Netlify, wait for HTTPS to become active, then add that exact domain and callback path to Supabase Redirect URLs.

Alternative static hosts can be used, but must serve the contents of ssu_portal_project over HTTPS and use the correct Supabase redirect allowlist.

## 7. Backups and ongoing administration

- Use portal export buttons for an authorized, application-level copy of currently loaded records.
- Configure Supabase database backup/PITR options appropriate to the project plan and retention needs. Exported JSON is not a substitute for a database backup.
- Periodically test restoring a backup to a separate staging project.
- Restrict executive account access, remove permissions when an executive's term ends, and review audit logs.
- Keep student data access limited to named, authorized officers. Publish a privacy notice and decide who may collect, view, export, retain, and delete student contact details.
- Monitor Supabase Auth and database logs. Keep dependencies updated.

## Known limitations to resolve/confirm before public launch

- The website is a static frontend; Supabase supplies authentication and the database.
- The President contact form uses the visitor's email application (mailto:); it does not send mail from a server.
- Excel import/export depends on SheetJS being available from its CDN and requires internet access; CSV is the fallback.
- No real student data, official executive names, official President email, Google OAuth credentials, or production domain are included in the repository.
- This guide does not certify a live Supabase project or hosting account. Complete the tests above before calling the site production-ready.
