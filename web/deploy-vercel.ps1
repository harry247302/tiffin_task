# Build the Flutter web app against your live backend and deploy it to Vercel.
# Usage:  .\deploy-vercel.ps1 -Api https://your-backend.onrender.com
# First time only:  npm i -g vercel ; vercel login
param(
  [Parameter(Mandatory = $true)][string]$Api,
  [string]$Project = "tiffin-web"
)
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

if ($Api -notmatch '^https?://[A-Za-z0-9.-]+(:\d+)?$') {
  throw "-Api must be a real address like https://tiffin-api.onrender.com (no <, >, spaces or trailing slash). Got: $Api"
}

flutter build web --release "--dart-define=API_BASE_URL=$Api"
if ($LASTEXITCODE -ne 0) { throw "flutter build failed" }

Set-Location build\web   # contains vercel.json (SPA rewrite copied from web/web)
vercel --prod --yes --name $Project
