param(
  [Parameter(Mandatory=$true)][string]$Image,
  [Parameter(Mandatory=$true)][int]$DiskNumber
)
$ErrorActionPreference = 'Stop'
$disk = Get-Disk -Number $DiskNumber -ErrorAction Stop
if ($disk.BusType -ne 'USB' -or $disk.IsBoot -or $disk.IsSystem) {
  throw 'El destino no es una memoria USB segura.'
}
if ($disk.IsReadOnly) { throw 'La memoria está protegida contra escritura.' }
$source = Get-Item -LiteralPath $Image -ErrorAction Stop
if ($source.Length -le 0 -or $source.Length -gt $disk.Size) {
  throw 'Imagen vacía o más grande que el disco.'
}
$targetPath = '\\.\PHYSICALDRIVE' + $DiskNumber
# Windows may prevent opening mounted volumes. Stop instead of silently
# formatting/unmounting another drive. Run elevated and dismount manually.
$input = [System.IO.File]::OpenRead($source.FullName)
$output = $null
try {
  $output = New-Object System.IO.FileStream(
    $targetPath,
    [System.IO.FileMode]::Open,
    [System.IO.FileAccess]::Write,
    [System.IO.FileShare]::ReadWrite,
    1048576,
    [System.IO.FileOptions]::WriteThrough
  )
  $buffer = New-Object byte[] (1048576)
  $count = [int64]0
  while (($read = $input.Read($buffer, 0, $buffer.Length)) -gt 0) {
    $output.Write($buffer, 0, $read)
    $count += $read
    Write-Output "PROGRESS:$count"
  }
  $output.Flush()
} finally {
  if ($null -ne $output) { $output.Dispose() }
  $input.Dispose()
}
