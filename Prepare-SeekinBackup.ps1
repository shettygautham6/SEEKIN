# Run in a private PowerShell terminal. PostgreSQL prompts for the password.
param(
    [string]$ClientBin = 'C:\Tools\PostgreSQL17\bin'
)

$ErrorActionPreference = 'Stop'
$backupRoot = [IO.Path]::GetFullPath((Read-Host 'Existing private folder on an encrypted volume'))
$repo = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')
if ($backupRoot.TrimEnd('\').Equals($repo, [StringComparison]::OrdinalIgnoreCase) -or
    $backupRoot.StartsWith("$repo\", [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Choose a backup folder outside the repository.'
}
$destination = Get-Item -LiteralPath $backupRoot
for ($folder = $destination; $null -ne $folder; $folder = $folder.Parent) {
    if (!$folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Choose a regular local folder without linked or redirected parent folders.'
    }
}

$dbHost = Read-Host 'Supabase Direct or Session pooler hostname'
$dbUser = Read-Host 'Database username from Connect'
$dbName = Read-Host 'Database name from Connect'
$certificate = Get-Item -LiteralPath (Read-Host 'Trusted Supabase CA certificate file')
$oldMode = $env:PGSSLMODE
$oldCert = $env:PGSSLROOTCERT
$oldOptions = $env:PGOPTIONS
$oldPassword = $env:PGPASSWORD
$connection = @('-h', $dbHost, '-p', '5432', '-U', $dbUser, '-W')

function Invoke-BackupClient {
    param([string]$Name, [string[]]$Arguments, [string]$ErrorFile)
    & (Join-Path $ClientBin "$Name.exe") @Arguments 2> $ErrorFile
    if ($LASTEXITCODE -ne 0) {
        throw "$Name failed. Review its diagnostic file privately. Treat this backup as incomplete."
    }
}

$backup = Join-Path $destination.FullName ('seekin-backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $backup | Out-Null
try {
    $env:PGSSLMODE = 'verify-full'
    $env:PGSSLROOTCERT = $certificate.FullName
    $env:PGOPTIONS = '-c default_transaction_read_only=on'
    $env:PGPASSWORD = $null

    $archive = Join-Path $backup 'seekin.dump'
    Invoke-BackupClient 'pg_dump' ($connection + @('-d', $dbName, '-Fc', '-f', $archive)) (Join-Path $backup 'pg_dump.stderr.txt')
    Invoke-BackupClient 'pg_dumpall' ($connection + @('-l', $dbName, '--roles-only', '--no-role-passwords', '-f', (Join-Path $backup 'roles.sql'))) (Join-Path $backup 'pg_dumpall.stderr.txt')
    Invoke-BackupClient 'pg_restore' @('--list', '-f', (Join-Path $backup 'archive-toc.txt'), $archive) (Join-Path $backup 'pg_restore-list.stderr.txt')
    Invoke-BackupClient 'pg_restore' @('--file=NUL', $archive) (Join-Path $backup 'pg_restore-read.stderr.txt')
    Get-ChildItem -LiteralPath $backup -File |
        Get-FileHash -Algorithm SHA256 |
        Select-Object @{Name='File'; Expression={ Split-Path -Leaf $_.Path }}, Hash |
        Export-Csv -NoTypeInformation -LiteralPath (Join-Path $backup 'sha256.csv')
    Write-Output 'Archive, role export and archive decoding checks completed. Review diagnostics and coverage privately.'
}
finally {
    $env:PGSSLMODE = $oldMode
    $env:PGSSLROOTCERT = $oldCert
    $env:PGOPTIONS = $oldOptions
    $env:PGPASSWORD = $oldPassword
}
