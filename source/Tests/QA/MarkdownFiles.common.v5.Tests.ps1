<#
    .NOTES
        To run manually:

        $pathToHQRMTests = Join-Path -Path (Get-Module DscResource.Test).ModuleBase -ChildPath 'Tests/QA'
        $container = New-PesterContainer -Path "$pathToHQRMTests/MarkdownFiles.common.v5.Tests.ps1" -Data @{
            ProjectPath = '.'
            SourcePath  = './source'
        }

        Invoke-Pester -Container $container -Output Detailed
#>
[System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
param
(
    [Parameter()]
    [System.String]
    $ProjectPath,

    [Parameter()]
    [System.String]
    $SourcePath,

    [Parameter()]
    [System.String[]]
    $ExcludeSourceFile,

    [Parameter(ValueFromRemainingArguments = $true)]
    $Args
)

# Only check source repositories with Pester 5.1 or higher.
if ((Get-Module -Name Pester).Version -lt '5.1.0' -or -not $ProjectPath)
{
    return
}

Describe 'Common Tests - Validate Markdown Files' -Tag 'Markdown', 'Common Tests - Validate Markdown Files' {
    It 'Should not have any Markdown style errors' {
        if (-not (Get-Command -Name 'npm' -ErrorAction SilentlyContinue))
        {
            Write-Warning -Message 'Install Node.js with npm to check Markdown style.'
            Set-ItResult -Skipped -Because 'npm is not available'
            return
        }

        $markdownFiles = @(
            Get-ChildItem -LiteralPath $ProjectPath -File -Filter '*.md'

            if ($SourcePath)
            {
                # Use the private filter without exporting it to other tests.
                $module = Import-Module -Name 'DscResource.Test' -PassThru
                & $module {
                    param ($SourcePath, $ExcludeSourceFile)

                    Get-ChildItem -LiteralPath $SourcePath -File -Filter '*.md' -Recurse |
                        WhereSourceFileNotExcluded -ExcludeSourceFile $ExcludeSourceFile
                } $SourcePath $ExcludeSourceFile
            }
        )

        if (-not $markdownFiles)
        {
            Set-ItResult -Skipped -Because 'there are no Markdown files'
            return
        }

        # Run from the repository root so paths in the report are relative to it.
        Push-Location -LiteralPath $ProjectPath -ErrorAction Stop
        try
        {
            $configPath = '.markdownlint.json'
            if (-not (Test-Path -LiteralPath $configPath -PathType Leaf))
            {
                $configPath = Join-Path -Path $PSScriptRoot -ChildPath '../../Config/markdownlint.json'
            }

            $paths = @(Resolve-Path -LiteralPath $markdownFiles.FullName -Relative)
            $report = npm exec --yes --ignore-scripts '--' markdownlint-cli@0.50.1 --config $configPath @paths 2>&1
            $LASTEXITCODE | Should -Be 0 -Because ("markdownlint should succeed.`n" + ($report -join "`n"))
        }
        finally
        {
            Pop-Location
        }
    }
}
