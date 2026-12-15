param(
    [string]$OutRoot = (Join-Path (Split-Path -Parent $PSScriptRoot) "assets\audio")
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path $OutRoot)) {
    New-Item -ItemType Directory -Path $OutRoot -Force | Out-Null
}

function Write-SynthWav {
    param(
        [string]$Path,
        [double]$DurationSec,
        [scriptblock]$SampleFn,
        [int]$SampleRate = 22050
    )
    $count = [int]($DurationSec * $SampleRate)
    $pcm = New-Object byte[] ($count * 2)
    for ($i = 0; $i -lt $count; $i++) {
        $t = $i / [double]$SampleRate
        $p = $i / [double]$count
        $val = & $SampleFn $t $p
        if ($val -gt 0.98) { $val = 0.98 }
        if ($val -lt -0.98) { $val = -0.98 }
        $s = [int16]([Math]::Round($val * 32767.0))
        $bytes = [BitConverter]::GetBytes($s)
        $pcm[$i * 2] = $bytes[0]
        $pcm[$i * 2 + 1] = $bytes[1]
    }
    $fs = [IO.File]::Create($Path)
    $bw = New-Object IO.BinaryWriter($fs)
    $bw.Write([Text.Encoding]::ASCII.GetBytes("RIFF"))
    $bw.Write([int32](36 + $pcm.Length))
    $bw.Write([Text.Encoding]::ASCII.GetBytes("WAVE"))
    $bw.Write([Text.Encoding]::ASCII.GetBytes("fmt "))
    $bw.Write([int32]16)
    $bw.Write([int16]1)
    $bw.Write([int16]1)
    $bw.Write([int32]$SampleRate)
    $bw.Write([int32]($SampleRate * 2))
    $bw.Write([int16]2)
    $bw.Write([int16]16)
    $bw.Write([Text.Encoding]::ASCII.GetBytes("data"))
    $bw.Write([int32]$pcm.Length)
    $bw.Write($pcm)
    $bw.Flush()
    $bw.Close()
}

$pi2 = [Math]::PI * 2.0

Write-SynthWav (Join-Path $OutRoot "sfx_propulsion.wav") 0.24 { param($t,$p)
    $env = [Math]::Sin($p * [Math]::PI) * 0.45
    $freq = 140.0 + 70.0 * [Math]::Sin($p * [Math]::PI)
    [Math]::Sin($pi2 * $freq * $t) * $env
}

Write-SynthWav (Join-Path $OutRoot "sfx_disparo.wav") 0.16 { param($t,$p)
    $env = [Math]::Exp(-$p * 7.0) * 0.65
    $freq = 760.0 - 460.0 * $p
    [Math]::Sin($pi2 * $freq * $t) * $env
}

Write-SynthWav (Join-Path $OutRoot "sfx_impacto.wav") 0.14 { param($t,$p)
    $env = [Math]::Exp(-$p * 9.0) * 0.7
    $freq = 320.0 * (1.0 - 0.55 * $p)
    ([Math]::Sin($pi2 * $freq * $t) + 0.35 * [Math]::Sin($pi2 * ($freq * 2.1) * $t)) * $env
}

Write-SynthWav (Join-Path $OutRoot "sfx_dano.wav") 0.22 { param($t,$p)
    $env = [Math]::Exp(-$p * 5.5) * 0.72
    $freq = 190.0 - 95.0 * $p
    ([Math]::Sin($pi2 * $freq * $t) + 0.4 * [Math]::Sin($pi2 * ($freq * 1.41) * $t)) * $env
}

Write-SynthWav (Join-Path $OutRoot "sfx_recoleccion.wav") 0.28 { param($t,$p)
    $env = [Math]::Exp(-$p * 4.5) * 0.6
    $freq = if ($p -lt 0.45) { 520.0 } else { 780.0 }
    [Math]::Sin($pi2 * $freq * $t) * $env
}

Write-SynthWav (Join-Path $OutRoot "sfx_curacion.wav") 0.36 { param($t,$p)
    $env = [Math]::Sin($p * [Math]::PI) * [Math]::Exp(-$p * 2.2) * 0.62
    $freq = 440.0 + 440.0 * $p
    ([Math]::Sin($pi2 * $freq * $t) + 0.5 * [Math]::Sin($pi2 * ($freq * 1.5) * $t)) * $env * 0.75
}

Write-SynthWav (Join-Path $OutRoot "sfx_captura_atp.wav") 0.55 { param($t,$p)
    $env = [Math]::Exp(-$p * 3.0) * 0.68
    $f = if ($p -lt 0.33) { 440.0 } elseif ($p -lt 0.66) { 660.0 } else { 880.0 }
    ([Math]::Sin($pi2 * $f * $t) + 0.4 * [Math]::Sin($pi2 * ($f * 2.0) * $t)) * $env * 0.75
}

Write-SynthWav (Join-Path $OutRoot "sfx_activacion_buff.wav") 0.35 { param($t,$p)
    $env = [Math]::Exp(-$p * 3.5) * 0.64
    $freq = 580.0 + 520.0 * $p
    ([Math]::Sin($pi2 * $freq * $t) + 0.3 * [Math]::Sin($pi2 * ($freq * 1.25) * $t)) * $env
}

Write-SynthWav (Join-Path $OutRoot "sfx_entrada_toxica.wav") 0.30 { param($t,$p)
    $env = [Math]::Sin($p * [Math]::PI) * 0.55
    $mod = 1.0 + 0.25 * [Math]::Sin($pi2 * 18.0 * $t)
    [Math]::Sin($pi2 * (175.0 * $mod) * $t) * $env
}

Write-SynthWav (Join-Path $OutRoot "sfx_muerte.wav") 0.42 { param($t,$p)
    $env = [Math]::Exp(-$p * 4.0) * 0.75
    $freq = 280.0 * [Math]::Exp(-$p * 1.8)
    ([Math]::Sin($pi2 * $freq * $t) + 0.45 * [Math]::Sin($pi2 * ($freq * 0.7) * $t)) * $env
}

Write-SynthWav (Join-Path $OutRoot "sfx_reaparicion.wav") 0.34 { param($t,$p)
    $env = [Math]::Sin($p * [Math]::PI) * 0.60
    $freq = 260.0 + 480.0 * ($p * $p)
    ([Math]::Sin($pi2 * $freq * $t) + 0.35 * [Math]::Sin($pi2 * ($freq * 2.0) * $t)) * $env * 0.8
}

Write-Output "GENERATED_AUDIO_WAVS_OK: $OutRoot"
