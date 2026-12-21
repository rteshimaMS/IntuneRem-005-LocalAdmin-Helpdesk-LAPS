# Cuenta local "helpdesk" gestionada por Windows LAPS

Par de scripts para **Microsoft Intune → Devices → Scripts and remediations**.

| Archivo | Rol |
|---|---|
| `Detect-LocalAdmin-Helpdesk-LAPS.ps1` | Detection script |
| `Remediate-LocalAdmin-Helpdesk-LAPS.ps1` | Remediation script |

## Qué detecta
Cumple si la cuenta `helpdesk` existe, está habilitada y es miembro de Administradores (se valida por ADSI y SID, compatible con equipos unidos a Entra).

## Qué remedia
Crea la cuenta si no existe, la habilita y la agrega a Administradores. Si la acaba de crear, fuerza `Invoke-LapsPolicyProcessing` para que LAPS rote la contraseña inicial. Si la cuenta ya existía, no cambia su contraseña.

## Códigos de salida
- **Detección:** `exit 0` = cumple (no se ejecuta la remediación) · `exit 1` = no cumple (Intune ejecuta la remediación).
- **Remediación:** `exit 0` = remediado · otro código = falló.

## Configuración recomendada en Intune
- Contexto: SYSTEM · PowerShell 64 bits: Sí (se relanza en 64 bits si hace falta)
- Enforce script signature check: No (o Sí, si firmás los scripts)

## Valores a completar antes de desplegar
| Variable | Qué completar / ajustar |
|---|---|
| `$Password` | Contraseña inicial temporal y compleja (LAPS la rota enseguida) |
| `$AccountName` | Nombre de la cuenta (en ambos scripts) |

> Los valores sensibles o propios de un entorno se reemplazaron por `<COMPLETAR: ...>`.

## Observaciones de la revisión
- Combinar con una política de Windows LAPS que apunte a esta cuenta (`AdministratorAccountName = helpdesk`).

## Probar antes de desplegar
Probalo en un grupo piloto de dispositivos. Para ejecutarlo manualmente como SYSTEM: `psexec -s -i powershell.exe`.

---
Validado automáticamente: la remediación corrige la misma condición que marca la detección (revisión del código, no del nombre).