function Resolve-WorkbenchOperationsClasspath([string]$Root, [string]$MainClass) {
    $target = Join-Path $Root 'backend/target'
    $classes = Join-Path $target 'classes'
    $classFile = $MainClass.Replace('.', '/') + '.class'
    if (Test-Path -LiteralPath (Join-Path $classes $classFile) -PathType Leaf) {
        return $classes + [IO.Path]::PathSeparator + (Join-Path $target 'dependency/*')
    }

    $lib = Join-Path $Root 'lib'
    $jar = Join-Path $lib 'workbench.jar'
    if (Test-Path -LiteralPath $jar -PathType Leaf) {
        return (Join-Path $lib '*')
    }
    throw 'Build the backend or unpack the workbench operations bundle before running this command.'
}
