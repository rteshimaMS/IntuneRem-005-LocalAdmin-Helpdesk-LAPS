<#
.SYNOPSIS
    Intune Remediations - DETECCION
    Verifica que exista la cuenta local "helpdesk", habilitada y miembro de Administradores,
    para que Windows LAPS la pueda gestionar.

.NOTES
    Exit 0 = Compliant    (no se ejecuta la remediacion)
    Exit 1 = NonCompliant (dispara el script de remediacion)
    Contexto: SYSTEM. Recomendado: "Run script in 64-bit PowerShell" = Yes.
#>

# El modulo Microsoft.PowerShell.LocalAccounts solo existe en PowerShell 64 bits.
# Si Intune lo lanza en 32 bits, se relanza en 64 bits.
if ($env:PROCESSOR_ARCHITEW6432) {
    & "$env:WINDIR\SysNative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath
    exit $LASTEXITCODE
}

$AccountName = "helpdesk"
$AdminsSid   = "S-1-5-32-544"   # BUILTIN\Administradores (independiente del idioma del SO)

# Se usa ADSI en lugar de Get-LocalGroupMember porque este ultimo falla
# en equipos Entra joined cuando el grupo tiene SIDs de Entra ID que no resuelve.
function Test-IsLocalAdmin {
    param([string]$UserSid)
    $groupName = (Get-LocalGroup -SID $AdminsSid).Name
    $group = [ADSI]"WinNT://$env:COMPUTERNAME/$groupName,group"
    foreach ($member in @($group.psbase.Invoke("Members"))) {
        try {
            $sidBytes = $member.GetType().InvokeMember("objectSid", "GetProperty", $null, $member, $null)
            $sid = New-Object System.Security.Principal.SecurityIdentifier($sidBytes, 0)
            if ($sid.Value -eq $UserSid) { return $true }
        }
        catch { continue }
    }
    return $false
}

try {
    $user = Get-LocalUser -Name $AccountName -ErrorAction SilentlyContinue

    if (-not $user) {
        Write-Output "NonCompliant: la cuenta '$AccountName' no existe"
        exit 1
    }

    if (-not $user.Enabled) {
        Write-Output "NonCompliant: la cuenta '$AccountName' existe pero esta deshabilitada"
        exit 1
    }

    if (-not (Test-IsLocalAdmin -UserSid $user.SID.Value)) {
        Write-Output "NonCompliant: la cuenta '$AccountName' no es miembro de Administradores"
        exit 1
    }

    Write-Output "Compliant: '$AccountName' existe, esta habilitada y es miembro de Administradores"
    exit 0
}
catch {
    Write-Output "Error en deteccion: $($_.Exception.Message)"
    exit 1
}
