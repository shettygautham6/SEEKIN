# SEEKIN Free-plan backup and rollback preparation

The owner runs the backup locally. Use PostgreSQL 17 client binaries alone. PostgreSQL Server, Docker and Supabase CLI are unnecessary for this native archive workflow. The database and the archive can be inspected without starting a local server.

## 1. Prepare the client and destination

Use a trusted PostgreSQL Windows binary distribution linked by [PostgreSQL](https://www.postgresql.org/download/windows/). Extract the client tools and supporting DLLs outside the repository. Check `pg_dump --version`, `pg_dumpall --version`, `pg_restore --version` and `psql --version`. Use major version 17 for this source. Use a private folder under your Windows profile on an encrypted volume. In Explorer's Security properties confirm that only your account and trusted system administrators can read it. Avoid synced folders.

In Supabase, open the existing SEEKIN project's **Connect** panel. Prefer **Direct** if IPv6 works, or **Session pooler** on port 5432 for IPv4. Use the exact displayed host, username and database. The pooler username includes the project identifier. Use the database password from your password manager. Enter it only in PostgreSQL's hidden password prompt. If it is unavailable, stop and coordinate any password reset separately. Download the project's CA certificate from Supabase if needed for TLS verification. [Connection guidance](https://supabase.com/docs/guides/database/connecting-to-postgres)

## 2. Create database and role archives

On this workstation, all four PostgreSQL 17.12 clients were verified under `C:\Tools\PostgreSQL17\bin`. In a private interactive PowerShell terminal, run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File C:\ecommerce\Prepare-SeekinBackup.ps1` to perform the archive, role export, archive index, full archive read and initial checksums. The execution policy applies to that process. Use an existing encrypted private destination. The helper creates an individual backup folder, requests a password through the native client prompts and saves diagnostics privately. The commands below are the manual alternative. After the policy, ACL and any Storage captures, regenerate the checksum manifest using Section 4.

Run these in your own PowerShell terminal after pointing `$pgBin` at the extracted client directory and `$backup` at the private backup folder. Do not copy any local settings or outputs into this repository or chat.

```powershell
$backup = Read-Host 'Private backup folder'
$pgBin = Read-Host 'PostgreSQL 17 client bin folder'
$dbHost = Read-Host 'Database or session pooler host'
$dbUser = Read-Host 'Database username exactly as shown'
$dbName = Read-Host 'Database name'
$env:PGSSLMODE = 'verify-full'
$env:PGSSLROOTCERT = Read-Host 'Trusted Supabase CA certificate file'
$connection = @('-h', $dbHost, '-p', '5432', '-U', $dbUser, '-W')

& "$pgBin/pg_dump.exe" @connection -d $dbName -Fc -f (Join-Path $backup 'seekin.dump')
if ($LASTEXITCODE -ne 0) { throw 'Database archive failed; stop and keep it private.' }
& "$pgBin/pg_dumpall.exe" @connection --database=$dbName --roles-only --no-role-passwords -f (Join-Path $backup 'roles.sql')
if ($LASTEXITCODE -ne 0) { throw 'Role export failed; stop and review privately.' }
```

The archive retains schema, data, policy definitions, ownership and ACLs visible to the dump user. The roles export omits role passwords and can include platform-managed roles. Review it privately and restore only user-managed roles and appropriate memberships. Do not replay platform role definitions into a Supabase project. Also verify the archive contains expected Auth data and managed-schema customizations. A permissions error or missing required object means the backup is incomplete. [PostgreSQL archive format](https://www.postgresql.org/docs/17/app-pgdump.html) · [Supabase restore guide](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)

## 3. Capture policies and finance grants

Run the following two SELECT queries separately in SQL Editor. Download their results directly to the private backup folder. The first includes all Auth and Storage policies as well as the three public policies changed by the migration. The five affected policies are the three named public policies and `seekin_private_docs_customer_proof_select` and `seekin_private_docs_owner_select` on `storage.objects`.

```sql
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check,
       format('CREATE POLICY %I ON %I.%I AS %s FOR %s TO %s%s%s;',
         policyname, schemaname, tablename, permissive, cmd,
         (SELECT string_agg(CASE WHEN role_name = 'public' THEN 'PUBLIC' ELSE quote_ident(role_name) END, ', ' ORDER BY role_name)
          FROM unnest(roles) AS r(role_name)),
         CASE WHEN qual IS NULL THEN '' ELSE format(' USING (%s)', qual) END,
         CASE WHEN with_check IS NULL THEN '' ELSE format(' WITH CHECK (%s)', with_check) END
       ) AS create_policy_sql
FROM pg_policies
WHERE schemaname IN ('auth', 'storage')
   OR (schemaname = 'public' AND policyname IN (
     'inventory_balances_admin_select', 'inventory_movements_admin_select',
     'manual_pay_sub_self_or_admin_select'))
ORDER BY schemaname, tablename, policyname;
```

```sql
SELECT p.oid::regprocedure AS routine, p.proowner::regrole AS owner,
       p.proacl AS stored_acl, p.proacl IS NULL AS uses_default_acl,
       a.grantor::regrole AS grantor,
       CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE a.grantee::regrole::text END AS grantee,
       a.privilege_type, a.is_grantable,
       has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_execute
FROM pg_proc p
CROSS JOIN LATERAL aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
WHERE p.oid IN (
  to_regprocedure('public.admin_verify_manual_payment(uuid,text,text,text)'),
  to_regprocedure('public.admin_record_refund(uuid,bigint,text,text)'))
ORDER BY routine, grantor, grantee;
```

Check the archive listing for custom triggers on `auth.users`, including triggers calling public functions, and any custom Storage triggers. Keep schema policy captures even when the archive contains the same objects. Dashboard Auth provider settings and external secrets are separate from the SQL archive. Keep any necessary settings in a private backup record.

## 4. Storage objects and integrity

For disaster recovery, export any irreplaceable objects from both buckets via the Storage dashboard for a small number of files, or use Supabase's documented Storage transfer workflow for larger sets. Preserve bucket names and object keys. Save private proofs in the encrypted folder, check object counts and sizes, and hash the local copies. The migration itself changes policies and leaves object bytes in place. Database archives capture Storage metadata. [Supabase backup coverage](https://supabase.com/docs/guides/platform/backups) · [Storage transfer guidance](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)

```powershell
& "$pgBin/pg_restore.exe" --list -f (Join-Path $backup 'archive-toc.txt') (Join-Path $backup 'seekin.dump')
if ($LASTEXITCODE -ne 0) { throw 'Archive index could not be read.' }
& "$pgBin/pg_restore.exe" --file=NUL (Join-Path $backup 'seekin.dump')
if ($LASTEXITCODE -ne 0) { throw 'Full archive read failed.' }
Get-ChildItem -LiteralPath $backup -File -Recurse |
  Where-Object Name -ne 'sha256.csv' |
  Get-FileHash -Algorithm SHA256 |
  Export-Csv -NoTypeInformation -LiteralPath (Join-Path $backup 'sha256.csv')
```

Check the index privately for expected application relations and data, Auth data, custom policies and ACLs. The archive read validates decoding. A restore rehearsal is needed to establish recovery and compatibility.

## 5. Isolated restore and targeted rollback

Check your Supabase Dashboard project list across organizations where you are an Owner or Administrator. The Free plan permits two active free projects across those organizations. Actual availability requires your Dashboard confirmation. Use a separate, empty authorized project with matching PostgreSQL major and sufficient quota. Disable outward integrations and use designated test accounts. [Supabase Free project limits](https://supabase.com/docs/guides/platform/billing-on-supabase)

On the isolated target, compare managed schemas, enable required extensions, and restore reviewed custom roles before application objects. Use the archive TOC to select compatible application objects and data and the required Auth data. Preserve the target's managed schema definitions, then apply reviewed custom Auth and Storage policies and triggers. Avoid blindly restoring managed roles, schema definitions, or Storage object metadata. Re-create bucket settings and restore object bytes through the Storage API. Verify ownership and proof access with test accounts. Run the selected archive using `pg_restore --exit-on-error --single-transaction --use-list=<reviewed-list> --dbname=<staging-database>` with staging host and user arguments and a hidden password prompt. Reconcile schema versions, row counts, policies and ACLs before testing the exact migration. [Supabase managed-schema restore guidance](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)

**Targeted rollback SQL draft.** Finalize it only after capturing the five exact definitions and both RPC ACLs. Put the completed script beside the private backup. Restore the prior effective grants using the actual grantees, grantors, and grant options. An implicit PUBLIC grant can be restored as an explicit equivalent if the role can apply it. Check for inherited access and avoid changing role memberships. An exact catalog rollback that requires a different grantor must be reviewed separately. This draft intentionally aborts until the capture-specific statements and checks have been inserted and reviewed.

```sql
BEGIN;
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.schema_versions WHERE version = '3.0.1-access-hardening'
  ) THEN
    RAISE EXCEPTION 'Expected the access-hardening migration marker';
  END IF;
  RAISE EXCEPTION 'Rollback draft: insert reviewed policy and ACL statements before use';
END;
$$;

-- For each of the five policies, DROP POLICY by its exact name and relation,
-- then paste the captured CREATE POLICY statement.
-- Restore only the changed EXECUTE grants for the two exact RPC signatures
-- from the ACL captures. Compare both effective and direct privileges.
-- Verify all five policies and both ACLs before reconciling the marker.
-- DELETE FROM public.schema_versions WHERE version = '3.0.1-access-hardening';
COMMIT;
```

Validate the completed rollback in staging after applying the migration there. A post-commit rollback would restore the earlier exposure. Treat it as a separately approved recovery operation.
