<#
.SYNOPSIS
    Intune Remediations - REMEDIACION
    Crea la cuenta local "helpdesk" si no existe, la habilita y la agrega a Administradores.
    Despues Windows LAPS toma el control y rota la password.

.NOTES
    - Si la cuenta ya existe, NO se modifica su password (la gestiona LAPS).
    - Al crear la cuenta se fuerza un ciclo de LAPS para que rote la password inicial
      sin esperar el procesamiento en segundo plano (~1 hora).
    Contexto: SYSTEM. Recomendado: "Run script in 64-bit PowerShell" = Yes.
#>

# El modulo Microsoft.PowerShell.LocalAccounts solo existe en PowerShell 64 bits.
# Si Intune lo lanza en 32 bits, se relanza en 64 bits.
if ($env:PROCESSOR_ARCHITEW6432) {
    & "$env:WINDIR\SysNative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath
    exit $LASTEXITCODE
}

$AccountName = "helpdesk"
$Password    = '<COMPLETAR: password inicial temporal y compleja (LAPS la rota al crear la cuenta)>'
$FullName    = "Helpdesk"
$Description = "Cuenta de soporte gestionada por LAPS"   # max. 48 caracteres
$AdminsSid   = "S-1-5-32-544"                            # BUILTIN\Administradores (independiente del idioma)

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
    $actions = @()
    $created = $false

    $user = Get-LocalUser -Name $AccountName -ErrorAction SilentlyContinue

    # 1. Crear o habilitar la cuenta
    if (-not $user) {
        $securePwd = ConvertTo-SecureString $Password -AsPlainText -Force
        $user = New-LocalUser -Name $AccountName `
                              -Password $securePwd `
                              -FullName $FullName `
                              -Description $Description `
                              -PasswordNeverExpires `
                              -AccountNeverExpires `
                              -ErrorAction Stop
        $created = $true
        $actions += "cuenta creada"
    }
    elseif (-not $user.Enabled) {
        Enable-LocalUser -Name $AccountName -ErrorAction Stop
        $actions += "cuenta habilitada"
    }

    # 2. Asegurar membresia en Administradores
    if (-not (Test-IsLocalAdmin -UserSid $user.SID.Value)) {
        $groupName = (Get-LocalGroup -SID $AdminsSid).Name
        $group = [ADSI]"WinNT://$env:COMPUTERNAME/$groupName,group"
        $group.Add("WinNT://$env:COMPUTERNAME/$AccountName,user")
        $actions += "agregada a $groupName"
    }

    # 3. Si se acaba de crear, forzar ciclo de Windows LAPS para que rote la password inicial
    if ($created) {
        if (Get-Command Invoke-LapsPolicyProcessing -ErrorAction SilentlyContinue) {
            try {
                Invoke-LapsPolicyProcessing -ErrorAction Stop
                $actions += "ciclo LAPS forzado"
            }
            catch {
                $actions += "no se pudo forzar LAPS: $($_.Exception.Message)"
            }
        }
        else {
            $actions += "Windows LAPS no disponible en el equipo"
        }
    }

    if ($actions.Count -eq 0) { $actions += "sin cambios necesarios" }

    Write-Output ("Remediado: " + ($actions -join "; "))
    exit 0
}
catch {
    Write-Output "Error en remediacion: $($_.Exception.Message)"
    exit 1
}
