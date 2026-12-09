# =====================================================================
#  Windows Kitchen - reports disk usage and running services, and
#  cleans the temp folder.
#
#  Optional settings (environment variables):
#    CLEAN_DIR    folder to clean                 (default: $env:TEMP)
#    CLEAN_DAYS   delete files older than N days  (default: 7)
#    SIMULATE_FAILURE=windows  -> fail on purpose (to test the pipeline)
# =====================================================================
$ErrorActionPreference = 'Stop'

$cleanDir  = if ($env:CLEAN_DIR)  { $env:CLEAN_DIR }       else { $env:TEMP }
$cleanDays = if ($env:CLEAN_DAYS) { [int]$env:CLEAN_DAYS } else { 7 }

Write-Output "=== Windows Kitchen on $env:COMPUTERNAME as $env:USERNAME - $(Get-Date) ==="

if ($env:SIMULATE_FAILURE -eq 'windows') {
    Write-Output 'SIMULATED FAILURE: the Windows kitchen caught fire on purpose!'
    exit 1
}

# ---------- 1. disk usage ----------------------------------------------
Write-Output ''
Write-Output '--- Disk usage ---'
$disks = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' |
    Select-Object DeviceID,
        @{ n = 'Size(GB)'; e = { [math]::Round($_.Size / 1GB, 1) } },
        @{ n = 'Free(GB)'; e = { [math]::Round($_.FreeSpace / 1GB, 1) } },
        @{ n = 'Used%';    e = { [math]::Round(100 - $_.FreeSpace / $_.Size * 100, 0) } }
$disks | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

# ---------- 2. running services ----------------------------------------
$running = @(Get-Service -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running')
Write-Output "--- Running services: $($running.Count) (first 15 shown) ---"
$running | Sort-Object DisplayName | Select-Object -First 15 Name, DisplayName |
    Format-Table -AutoSize | Out-String -Width 200 | Write-Output

# ---------- 3. clean the temp folder -----------------------------------
$cutoff  = (Get-Date).AddDays(-$cleanDays)
$old     = @(Get-ChildItem -Path $cleanDir -File -Recurse -Force -ErrorAction SilentlyContinue |
             Where-Object LastWriteTime -lt $cutoff)
$deleted = 0; $freed = 0; $skipped = 0
foreach ($f in $old) {
    try {
        $size = $f.Length
        Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop
        $deleted++; $freed += $size
    } catch {
        $skipped++          # file is in use by another program - leave it
    }
}
Write-Output "--- Temp cleanup: $cleanDir ---"
Write-Output ("deleted {0} file(s) older than {1} day(s), freed {2:N1} MB, skipped {3} locked file(s)" -f $deleted, $cleanDays, ($freed / 1MB), $skipped)

# ---------- 4. summary -------------------------------------------------
$sys = $disks | Where-Object DeviceID -eq $env:SystemDrive
Write-Output ''
Write-Output '------------------ Windows Kitchen summary ------------------'
Write-Output ("{0,-22} {1}% used, {2} GB free" -f "System drive $($env:SystemDrive)", $sys.'Used%', $sys.'Free(GB)')
Write-Output ("{0,-22} {1}" -f 'Running services:', $running.Count)
Write-Output ("{0,-22} {1} ({2:N1} MB freed)" -f 'Temp files deleted:', $deleted, ($freed / 1MB))
Write-Output '-------------------------------------------------------------'
Write-Output 'Windows kitchen is clean.'
exit 0
