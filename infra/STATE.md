# Terraform Remote State

The Terraform state lives in an S3 bucket instead of `infra/terraform.tfstate`.

## 1. Create the bucket (once per project)

Run from inside the devcontainer, with `aws sts get-caller-identity` working.

```bash
BUCKET=clc3-proj-tfstate-977   # S3 names are globally unique
REGION=eu-north-1              # the only Region this account may use

aws s3api create-bucket \
  --bucket "$BUCKET" \
  --region "$REGION" \
  --create-bucket-configuration LocationConstraint="$REGION"

# Keeps previous versions so a corrupted or truncated state can be recovered.
aws s3api put-bucket-versioning \
  --bucket "$BUCKET" \
  --versioning-configuration Status=Enabled

# The state contains the database password in plaintext.
aws s3api put-bucket-encryption \
  --bucket "$BUCKET" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

aws s3api put-public-access-block \
  --bucket "$BUCKET" \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

## 2. Migrate

```bash
cd infra
terraform init -migrate-state
```

Terraform asks whether to copy the existing local state to S3; answer `yes`.
Then confirm nothing changed:

```bash
terraform plan            # must report no unexpected changes
aws s3 ls "s3://$BUCKET/infra/"
```
