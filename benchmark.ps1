param(
    [int]$Trials = 5,
    [string]$BaselineImage = "cuda-inference:baseline",
    [string]$OptimizedImage = "cuda-inference:optimized"
)

$ErrorActionPreference = "Stop"

function Measure-Median([double[]]$Values) {
    $sorted = @($Values | Sort-Object)
    if ($sorted.Count % 2) { return $sorted[[int][Math]::Floor($sorted.Count / 2)] }
    return ($sorted[$sorted.Count / 2 - 1] + $sorted[$sorted.Count / 2]) / 2
}

function Measure-Image([string]$Label, [string]$Image) {
    $pulls = @()
    for ($trial = 1; $trial -le $Trials; $trial++) {
        docker image rm $Image 2>$null | Out-Null
        $timer = [Diagnostics.Stopwatch]::StartNew()
        docker pull $Image | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "docker pull failed for $Image" }
        $timer.Stop()
        $pulls += $timer.Elapsed.TotalSeconds
    }

    $sizes = @(docker image inspect --format '{{.Size}}' $Image)
    $sizeMiB = [Math]::Round(([double]$sizes[-1] / 1MB), 1)
    $starts = @()
    $first = @()
    $warm = @()
    for ($trial = 1; $trial -le $Trials; $trial++) {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $output = docker run --rm $Image 2>&1
        $code = $LASTEXITCODE
        $timer.Stop()
        if ($code -ne 0) { throw "docker run failed for $Image`: $output" }
        $starts += $timer.Elapsed.TotalSeconds
        foreach ($line in $output) {
            if ($line -match '^First inference: ([0-9.]+)s$') { $first += [double]$Matches[1] }
            if ($line -match '^Warm inference: ([0-9.]+)s$') { $warm += [double]$Matches[1] }
        }
    }
    [pscustomobject]@{
        Image = $Label
        SizeMiB = $sizeMiB
        PullMedianSeconds = [Math]::Round((Measure-Median $pulls), 3)
        ContainerRunMedianSeconds = [Math]::Round((Measure-Median $starts), 3)
        FirstInferenceMedianSeconds = [Math]::Round((Measure-Median $first), 3)
        WarmInferenceMedianSeconds = [Math]::Round((Measure-Median $warm), 3)
    }
}

docker info | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Docker daemon is unavailable" }
Measure-Image "Baseline" $BaselineImage
Measure-Image "Optimized" $OptimizedImage
