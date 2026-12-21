#Requires -Modules Pester

BeforeAll {
    $scriptRoot = Join-Path $PSScriptRoot ".." "scripts"
    $scriptFiles = Get-ChildItem $scriptRoot -Filter *.ps1
}

Describe "Estructura del repo" {
    It "Todos los scripts del plan existen" {
        foreach ($f in "comun.ps1", "diagnostico.ps1", "backup-registro.ps1", "restaurar-registro.ps1",
                       "desinstalar-completo.ps1", "instalar-vanguard.ps1", "desbanear-limpieza.ps1",
                       "verificar.ps1", "reparar-completo.ps1", "ejecutar-todo.ps1") {
            Test-Path (Join-Path $scriptRoot $f) | Should -BeTrue
        }
    }

    It "PLAN.md existe y referencia los scripts" {
        $plan = Get-Content (Join-Path $PSScriptRoot ".." "PLAN.md") -Raw
        $plan | Should -Match "diagnostico.ps1"
    }

    It "diagnostico.ps1 no comprueba vgk.sys en System32\drivers (falso positivo por diseno)" {
        $contenido = Get-Content (Join-Path $scriptRoot "diagnostico.ps1") -Raw
        $contenido | Should -Not -Match "System32\\drivers\\vgk\.sys"
    }

    It "diagnostico.ps1 evalua el servicio con -not (array -match ...) y no con -notmatch directo" {
        $contenido = Get-Content (Join-Path $scriptRoot "diagnostico.ps1") -Raw
        $contenido | Should -Match '\[bool\]\(\$query -match "RUNNING"\)'
        $contenido | Should -Not -Match '\$query -notmatch'
    }

    It "desinstalar-completo.ps1 usa -Recurse al borrar claves (sin prompts interactivos)" {
        $contenido = Get-Content (Join-Path $scriptRoot "desinstalar-completo.ps1") -Raw
        $contenido | Should -Match 'Remove-Item \$clave -Recurse -Force'
        $contenido | Should -Match 'Remove-Item \$_\.PSPath -Recurse -Force'
    }

    It "desinstalar-completo.ps1 no usa Stop-Service (evita el bloqueo indefinido con vgk)" {
        $contenido = Get-Content (Join-Path $scriptRoot "desinstalar-completo.ps1") -Raw
        $contenido | Should -Not -Match '(?m)^\s*Stop-Service'
    }

    It "desinstalar-completo.ps1 detiene y elimina los servicios con sc.exe (sin esperar)" {
        $contenido = Get-Content (Join-Path $scriptRoot "desinstalar-completo.ps1") -Raw
        $contenido | Should -Match 'sc\.exe stop \$svc'
        $contenido | Should -Match 'sc\.exe delete \$svc'
    }

    It "desinstalar-completo.ps1 programa el borrado de archivos bloqueados al reiniciar" {
        $contenido = Get-Content (Join-Path $scriptRoot "desinstalar-completo.ps1") -Raw
        $contenido | Should -Match 'MoveFileEx'
        $contenido | Should -Match '\$flagBorrarAlReiniciar = 0x4'
    }

    It "diagnostico.ps1 distingue instalacion ausente de instalacion corrupta" {
        $contenido = Get-Content (Join-Path $scriptRoot "diagnostico.ps1") -Raw
        $contenido | Should -Match '\$instalacionAusente'
        $contenido | Should -Not -Match 'Archivo corrupto/ausente'
    }
}

Describe "Sintaxis de los scripts" {
    It "Todos los .ps1 parsean sin errores" {
        foreach ($file in $scriptFiles) {
            $errors = $null
            $tokens = $null
            [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors) | Out-Null
            $errors | Should -BeNullOrEmpty -Because "el script $($file.Name) debe parsear"
        }
    }
}

Describe "comun.ps1" {
    BeforeAll {
        . (Join-Path $scriptRoot "comun.ps1")
    }

    It "Test-Admin devuelve un booleano" {
        Test-Admin | Should -BeOfType ([bool])
    }

    It "Write-LogEntry escribe en el log sin lanzar excepcion" {
        $tmp = New-TemporaryFile
        Write-LogEntry "mensaje de prueba" -LogFile $tmp.FullName
        Get-Content $tmp.FullName | Should -Match "mensaje de prueba"
        Remove-Item $tmp.FullName
    }
}

Describe "PSScriptAnalyzer" {
    BeforeAll {
        Import-Module PSScriptAnalyzer
    }

    It "Ningun script tiene errores de analyzer" {
        foreach ($file in $scriptFiles) {
            $hallazgos = Invoke-ScriptAnalyzer -Path $file.FullName -ExcludeRule PSAvoidUsingWriteHost -Severity Error,Warning
            $hallazgos | Should -BeNullOrEmpty -Because "$($file.Name) no debe tener errores"
        }
    }
}
