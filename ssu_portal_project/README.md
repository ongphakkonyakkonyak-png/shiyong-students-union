# Shiyong Students' Union — Student Records Portal

This package contains an updated SSU website and a Supabase/PostgreSQL security foundation.

## Confirmed governance rules

- The **President and General Secretary jointly approve** each executive account.
- Only **selected executives** receive explicit record permissions.
- Permissions are independent: view, add, edit, delete, and export.
- Public visitors see aggregate membership statistics only; individual student records are private.
- Student records support School (Class 6–12), College, and University levels.
- Student changes are written to an audit log.

## Files

- `index.html` — responsive SSU public website with a local-only portal interface preview.
- `supabase/schema.sql` — PostgreSQL tables, row-level security policies, two-office-holder approval function, audit trigger, and aggregate-only public statistics view.

## Important prototype limitation

The portal preview in `index.html` uses browser localStorage and a role selector to demonstrate the interface. It is **not authentication, not secure access control, and not multi-device storage**. Do not enter real student records into the preview or publish it as a live student database. Real permissions are enforced by the SQL policies only after the backend is deployed and connected.

## Production setup outline

1. Create a Supabase project and enable email/password or magic-link authentication. Require verified email and strong account recovery controls.
2. Run `supabase/schema.sql` in the Supabase SQL Editor.
3. Create the President and General Secretary user accounts through Supabase Auth. Obtain their auth user UUIDs, then bootstrap their profiles using the SQL Editor with the service-role context:

   ```sql
   insert into public.profiles (id, full_name, role, is_active)
   values
     ('PRESIDENT_AUTH_UUID', 'President', 'president', true),
     ('GENERAL_SECRETARY_AUTH_UUID', 'General Secretary', 'general_secretary', true)
   on conflict (id) do update set
     full_name = excluded.full_name, role = excluded.role, is_active = true;
   ```

   Replace the placeholder UUIDs and names with the actual office-holder accounts. Keep this bootstrap step restricted to the project owner.
4. Build the production frontend to use Supabase Auth and query the database directly with the public anon key. Never put the Supabase `service_role` key in client-side code.
5. An executive submits an access request. The President and General Secretary each approve it from their own authenticated account by calling `public.approve_executive_access(request_id)`. The requested permissions are applied only after both approvals.
6. Build the admin UI so approvers can set the requested permission JSON accurately and can review requests. Restrict account deactivation and permission revocation to a separately audited approver workflow before launch.
7. Add production-grade CSV/XLSX import/export, server-side validation, pagination, backups, rate limits, monitoring, and a privacy/retention policy. Test every RLS policy with separate anon, student, unprivileged executive, selected executive, President, and General Secretary accounts.
8. Deploy the frontend over HTTPS and configure the production domain, redirect URLs, email templates, and backup schedule.

## Permission model

| Role | View records | Add | Edit | Delete | Export | Approve executive access |
|---|---:|---:|---:|---:|---:|---:|
| Public visitor | No | No | No | No | No | No |
| Student | No | No | No | No | No | No |
| Executive without grant | No | No | No | No | No | No |
| Selected executive | Explicit grant | Explicit grant | Explicit grant | Explicit grant | Explicit grant | No |
| President | Yes | Yes | Yes | Yes | Yes | One of two approvals |
| General Secretary | Yes | Yes | Yes | Yes | Yes | One of two approvals |

The SQL file is a foundation, not a fully deployed service. Before production, complete and independently test the remaining account lifecycle workflows (rejection, revocation, role changes), input validation, and the actual frontend/backend integration.
