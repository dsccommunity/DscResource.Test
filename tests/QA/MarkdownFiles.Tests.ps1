Describe 'Common Tests - Validate Markdown Files' {
    It 'Should pass the shared rules and a single included Markdown file to npm' {
        $module = Import-Module -Name 'DscResource.Test' -PassThru
        $testPath = Join-Path -Path $module.ModuleBase -ChildPath 'Tests/QA/MarkdownFiles.common.v5.Tests.ps1'
        $sourcePath = New-Item -Path "$TestDrive/source" -ItemType Directory
        Set-Content -Path "$TestDrive/Read me.md" -Value '# Heading'
        Set-Content -Path "$TestDrive/source/excluded.md" -Value '#Bad'

        # Capture the arguments without downloading packages or requiring Node.js.
        Set-Content -Path "$TestDrive/npm.ps1" -Value @'
$args | Set-Content -Path './arguments.txt'
exit 0
'@
        $container = New-PesterContainer -Path $testPath -Data @{
            ProjectPath       = $TestDrive
            SourcePath        = $sourcePath.FullName
            ExcludeSourceFile = @('excluded.md')
        }

        $originalPath = $env:PATH
        try
        {
            $env:PATH = $TestDrive
            $result = Invoke-Pester -Container $container -Output None -PassThru
            $result.PassedCount | Should -Be 1
            $arguments = Get-Content -Path "$TestDrive/arguments.txt"
            $arguments | Should -Contain '--config'
            $configPath = $arguments[$arguments.IndexOf('--config') + 1]
            Get-Content -LiteralPath $configPath -Raw | Should -Be (Get-Content -LiteralPath "$PSScriptRoot/../../.markdownlint.json" -Raw)

            $files = @($arguments | Where-Object -FilterScript { $_ -like '*.md' })
            $files | Should -HaveCount 1
            $files[0] | Should -Be (Join-Path -Path '.' -ChildPath 'Read me.md')
        }
        finally
        {
            $env:PATH = $originalPath
        }
    }
}
