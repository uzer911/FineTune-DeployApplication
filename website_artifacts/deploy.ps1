# ============================================================
# deploy.ps1 — One-click deploy script for GenAI Application
# Run this whenever you want to redeploy everything to AWS
# Usage: Right-click → Run with PowerShell  OR  .\deploy.ps1
# ============================================================

$BUCKET         = "genaiapplication-91"
$CF_DIST_ID     = "E2T0I61N74NDHX"
$LAMBDA_NAME    = "endpoint-api-lambda"
$REGION         = "us-east-1"
$SCRIPT_DIR     = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "`n🚀 Starting deployment..." -ForegroundColor Cyan

# Step 1 — Upload index.html to S3
Write-Host "`n[1/3] Uploading index.html to S3..." -ForegroundColor Yellow
aws s3 cp "$SCRIPT_DIR\index.html" s3://$BUCKET/index.html --content-type "text/html"
aws s3 cp "$SCRIPT_DIR\cloudage_logo.jpeg" s3://$BUCKET/cloudage_logo.jpeg --content-type "image/jpeg"
Write-Host "✅ S3 upload done" -ForegroundColor Green

# Step 2 — Deploy Lambda (CORS fixed version)
Write-Host "`n[2/3] Deploying Lambda function..." -ForegroundColor Yellow
$TMP_DIR = "$env:TEMP\lambda_deploy"
New-Item -ItemType Directory -Path $TMP_DIR -Force | Out-Null
Copy-Item "$SCRIPT_DIR\lambda_function_CORS_FIXED.py" "$TMP_DIR\lambda_function.py" -Force
Compress-Archive -Path "$TMP_DIR\*" -DestinationPath "$env:TEMP\lambda_deploy.zip" -Force
aws lambda update-function-code --function-name $LAMBDA_NAME --region $REGION --zip-file "fileb://$env:TEMP\lambda_deploy.zip" --query "LastModified" --output text
Remove-Item -Recurse -Force $TMP_DIR, "$env:TEMP\lambda_deploy.zip" -ErrorAction SilentlyContinue
Write-Host "✅ Lambda deployed" -ForegroundColor Green

# Step 3 — Invalidate CloudFront cache
Write-Host "`n[3/3] Invalidating CloudFront cache..." -ForegroundColor Yellow
aws cloudfront create-invalidation --distribution-id $CF_DIST_ID --paths "/*" --query "Invalidation.Status" --output text
Write-Host "✅ CloudFront cache cleared" -ForegroundColor Green

Write-Host "`n✅ Deployment complete!" -ForegroundColor Cyan
Write-Host "🌐 Your app: https://d1ex9ju5143ogr.cloudfront.net`n" -ForegroundColor White
