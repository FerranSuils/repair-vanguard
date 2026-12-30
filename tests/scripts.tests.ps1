#Requires -Modules Pester

BeforeAll {
    $scriptRoot = Join-Path $PSScriptRoot ".." "scripts"
    $scriptFiles = Get-ChildItem $scriptRoot -Filter *.ps1
}

Describe "Repository structure" {
    It "All plan scripts exist" {
        foreach ($f in "comun.ps1", "diagnostico.ps1", "backup-registro.ps1", "restaurar-registro.ps1",
                       "desinstalar-completo.ps1", "instalar-vanguard.ps1", "desbanear-limpieza.ps1",
                       "verificar.ps1", "reparar-completo.ps1", "ejecutar-todo.ps1") {
            Test-Path (Join-Path $scriptRoot $f) | Should -BeTrue
        }
    }

    It "PLAN.md exists and references the scripts" {
        $plan = Get-Content (Join-Path $PSScriptRoot ".." "PLAN.md") -Raw
        $plan | Should -Match "diagnostico.ps1"
    }

    It "diagnostico.ps1 does not check vgk.sys in System32\drivers (false positive by design)" {
        $contenido = Get-Content (Join-Path $scriptRoot "diagnostico.ps1") -Raw
        $contenido | Should -Not -Match "System32\\drivers\\vgk\.sys"
    }

    It "diagnostico.ps1 evaluates the service with -not (array -match ...) and not with a direct -notmatch" {
        $contenido = Get-Content (Join-Path $scriptRoot "diagnostico.ps1") -Raw
        $contenido | Should -Match '\[bool\]\(\$query -match "RUNNING"\)'
        $contenido | Should -Not -Match '\$query -notmatch'
    }

    It "desinstalar-completo.ps1 uses -Recurse when deleting keys (no interactive prompts)" {
        $contenido = Get-Content (Join-Path $scriptRoot "desinstalar-completo.ps1") -Raw
        $contenido | Should -Match 'Remove-Item \$clave -Recurse -Force'
        $contenido | Should -Match 'Remove-Item \$_\.PSPath -Recurse -Force'
    }

    It "desinstalar-completo.ps1 does not use Stop-Service (avoids the indefinite block with vgk)" {
        $contenido = Get-Content (Join-Path $scriptRoot "desinstalar-completo.ps1") -Raw
        $contenido | Should -Not -Match '(?m)^\s*Stop-Service'
    }

    It "desinstalar-completo.ps1 stops and deletes the services with sc.exe (without waiting)" {
        $contenido = Get-Content (Join-Path $scriptRoot "desinstalar-completo.ps1") -Raw
        $contenido | Should -Match 'sc\.exe stop \$svc'
        $contenido | Should -Match 'sc\.exe delete \$svc'
    }

    It "desinstalar-completo.ps1 schedules deletion of locked files on restart" {
        $contenido = Get-Content (Join-Path $scriptRoot "desinstalar-completo.ps1") -Raw
        $contenido | Should -Match 'MoveFileEx'
        $contenido | Should -Match '\$flagBorrarAlReiniciar = 0x4'
    }

    It "diagnostico.ps1 distinguishes a missing installation from a corrupted installation" {
        $contenido = Get-Content (Join-Path $scriptRoot "diagnostico.ps1") -Raw
        $contenido | Should -Match '\$instalacionAusente'
        $contenido | Should -Match 'expected after desinstalar-completo.ps1'
        $contenido | Should -Not -Match 'Archivo corrupto/ausente'
    }
}

Describe "Script syntax" {
    It "All .ps1 files parse without errors" {
        foreach ($file in $scriptFiles) {
            $errors = $null
            $tokens = $null
            [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors) | Out-Null
            $errors | Should -BeNullOrEmpty -Because "script $($file.Name) must parse"
        }
    }
}

Describe "comun.ps1" {
    BeforeAll {
        . (Join-Path $scriptRoot "comun.ps1")
    }

    It "Test-Admin returns a boolean" {
        Test-Admin | Should -BeOfType ([bool])
    }

    It "Write-LogEntry writes to the log without throwing" {
        $tmp = New-TemporaryFile
        Write-LogEntry "test message" -LogFile $tmp.FullName
        Get-Content $tmp.FullName | Should -Match "test message"
        Remove-Item $tmp.FullName
    }
}

Describe "PSScriptAnalyzer" {
    BeforeAll {
        Import-Module PSScriptAnalyzer
    }

    It "No script has analyzer errors" {
        foreach ($file in $scriptFiles) {
            $hallazgos = Invoke-ScriptAnalyzer -Path $file.FullName -ExcludeRule PSAvoidUsingWriteHost -Severity Error,Warning
            $hallazgos | Should -BeNullOrEmpty -Because "$($file.Name) must have no errors"
        }
    }
}
