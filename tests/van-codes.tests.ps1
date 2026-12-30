#Requires -Modules Pester

BeforeAll {
    $repoRoot = Join-Path $PSScriptRoot ".."
    $catalogPath = Join-Path $repoRoot "scripts" "VanCodes.psd1"
}

Describe "VAN code catalog" {
    It "The catalog loads" {
        Test-Path $catalogPath | Should -BeTrue
        $catalog = Import-PowerShellDataFile -LiteralPath $catalogPath
        $catalog.Codes.Count | Should -Be 47
    }

    It "Every code has a description, an automatic action, and manual instructions" {
        $catalog = Import-PowerShellDataFile -LiteralPath $catalogPath
        foreach ($entry in $catalog.Codes) {
            $entry.Id | Should -Not -BeNullOrEmpty
            $entry.Title | Should -Not -BeNullOrEmpty
            $entry.Description | Should -Not -BeNullOrEmpty
            $entry.Auto | Should -Not -BeNullOrEmpty
            $entry.Source | Should -Match "support\.riotgames\.com"
            @($entry.Manual).Count | Should -BeGreaterThan 0
            foreach ($step in @($entry.Manual)) {
                $step | Should -Not -BeNullOrEmpty
            }
        }
    }

    It "Includes the codes from the Riot page" {
        $catalog = Import-PowerShellDataFile -LiteralPath $catalogPath
        $ids = @($catalog.Codes | ForEach-Object { $_.Id })
        foreach ($id in @(
            "RESTRICTION", "RESTRICTION1", "RESTRICTION3", "RESTRICTION4", "RESTRICTION5",
            "INCOMPATIBLE-SOFTWARE", "STATUS_VMD_9001", "OEM-DRIVER", "STATUS_SB_POLICY",
            "-117", "-104", "-102", "-101", "-92", "-83", "-81", "-79", "-72", "-1",
            "0", "6", "25", "57", "59", "68", "84",
            "128", "133", "135", "138", "140", "148", "152", "185", "193", "1067", "2266",
            "9001", "9002", "9003", "9004", "9005", "9006", "9051", "9090", "9100", "9101"
        )) {
            $ids | Should -Contain $id
        }
    }

    It "Repair-Vanguard.ps1 accepts -List, -Code, and -Name" {
        $script = Get-Content (Join-Path $repoRoot "Repair-Vanguard.ps1") -Raw
        $script | Should -Match "\[switch\] \`$List"
        $script | Should -Match "\[string\] \`$Code"
        $script | Should -Match "\[string\] \`$Name"
    }
}
