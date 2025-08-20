$ts = Get-Date -Format "yyyyMMdd_HHmmss"
$ex = @("*.pyc",".git",".venv","__pycache__",".pytest_cache",".mypy_cache",".ruff_cache","logs","*.log",".env")

$filesToArchive = Get-ChildItem -Recurse -File | ForEach-Object {
    $file = $_
    $exclude = $false
    
    # Check against each exclusion pattern
    foreach ($pattern in $ex) {
        # Check if the file name matches a file-specific pattern (e.g., .env, *.log)
        if ($file.Name -like $pattern) {
            $exclude = $true
            break
        }
        
        # Check if any directory in the path matches a directory pattern
        $pathParts = $file.DirectoryName.Split([System.IO.Path]::DirectorySeparatorChar)
        if ($pathParts -contains $pattern) {
            $exclude = $true
            break
        }
    }
    
    if (-not $exclude) {
        $file # Pass the file along the pipeline
    }
}

$dest="support_bundle_$ts.zip"
if ($filesToArchive) {
    Compress-Archive -Path $filesToArchive.FullName -DestinationPath $dest -Force
    Write-Host "Created $dest"
} else {
    Write-Host "No files found to archive."
}
