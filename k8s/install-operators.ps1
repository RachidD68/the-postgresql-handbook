<#
.SYNOPSIS
    Appendix G: install the operators the Lumina cluster needs, pinned.

.DESCRIPTION
    Downloads three release manifests from their projects' GitHub releases,
    checks each against the SHA-256 recorded below, applies it to the current
    kubectl context, and waits for the deployments to be ready:

      1. CloudNativePG 1.30.2          the PostgreSQL operator
      2. cert-manager 1.21.3           issues the certificates the plugin uses
      3. Barman Cloud plugin 0.16.0    backups and WAL archiving to object storage

    A manifest whose checksum differs is not applied. To move to a newer
    release, change the version, the URL, and the checksum together.

.EXAMPLE
    kind create cluster --name lumina-k8s --config k8s/kind-config.yaml
    k8s/install-operators.ps1
#>
[CmdletBinding()]
param(
    # kubectl context to install into. Defaults to the current context.
    [string]$Context = (kubectl config current-context)
)

$ErrorActionPreference = 'Stop'

$manifests = @(
    @{
        Name   = 'CloudNativePG 1.30.2'
        Url    = 'https://github.com/cloudnative-pg/cloudnative-pg/releases/download/v1.30.2/cnpg-1.30.2.yaml'
        Sha256 = 'ea4cc355b394e10661d30c6b409cefb19029dd973bccb76b1ed8c789985bc68c'
        Wait   = @('cnpg-system/cnpg-controller-manager')
    },
    @{
        Name   = 'cert-manager 1.21.3'
        Url    = 'https://github.com/cert-manager/cert-manager/releases/download/v1.21.3/cert-manager.yaml'
        Sha256 = 'c04a51295adda2b1a775146751f973e787190778c7f35180861d9678876e5c74'
        Wait   = @('cert-manager/cert-manager', 'cert-manager/cert-manager-webhook',
                   'cert-manager/cert-manager-cainjector')
    },
    @{
        Name   = 'Barman Cloud plugin 0.16.0'
        Url    = 'https://github.com/cloudnative-pg/plugin-barman-cloud/releases/download/v0.16.0/manifest.yaml'
        Sha256 = 'aee614683892dd4b44ff9f7afaca55254f1c28de17abbaa0552bf2e1228f7155'
        Wait   = @('cnpg-system/barman-cloud')
    }
)

$work = Join-Path ([IO.Path]::GetTempPath()) "lumina-k8s-$PID"
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $n = 0
    foreach ($m in $manifests) {
        $n++
        $file = Join-Path $work "manifest-$n.yaml"
        Invoke-WebRequest -Uri $m.Url -OutFile $file -UseBasicParsing
        $actual = (Get-FileHash -Path $file -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $m.Sha256) {
            throw "$($m.Name): checksum mismatch. Expected $($m.Sha256), got $actual. Nothing applied."
        }
        Write-Host "$($m.Name): checksum ok, applying"
        # --server-side: the CloudNativePG CRDs are too large for a client-side apply.
        kubectl --context $Context apply --server-side -f $file | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "$($m.Name): kubectl apply failed" }
        foreach ($d in $m.Wait) {
            $ns, $deploy = $d -split '/'
            kubectl --context $Context -n $ns rollout status "deployment/$deploy" --timeout=300s
            if ($LASTEXITCODE -ne 0) { throw "$($m.Name): $deploy did not become ready" }
        }
    }
}
finally {
    Remove-Item -Recurse -Force $work
}
