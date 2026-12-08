# cicd-ephemeral-frontends

Per-branch preview environments for static frontends on AWS. Every pull request gets its own URL, `https://<branch>.<your-domain>`, deployed by GitHub Actions and removed when the pull request closes. Everything is defined with Terraform.

The demo frontend in `apps/frontend` is plain HTML, CSS and JavaScript. There is no build step and there are no npm dependencies.

## Why

Reviewing a frontend change from a diff is hard. Reviewers and testers want to click through the change before it merges, without sharing one staging environment or waiting for a deploy slot. Here, every pull request deploys its own copy of the site, at its own subdomain, and cleans up after itself.

## How it works

```mermaid
flowchart LR
    subgraph GitHub
        PR[Pull request] -->|opened or updated| CI[CI workflow]
        PR -->|closed| CL[Cleanup workflow]
    end
    CI -->|aws s3 sync| S3[(S3 bucket<br/>one prefix per branch)]
    CL -->|aws s3 rm| S3
    U[Reviewer] -->|https://branch.example.com| R53[Route 53<br/>*.example.com]
    R53 --> CF[CloudFront<br/>+ WAF]
    CF -->|origin-request| LE[Lambda@Edge]
    LE -->|origin path = /branch| S3
```

1. **Deploy.** When a pull request is opened or updated, the `CI` workflow turns the branch name into a deployment name (`feature/Login_Page` becomes `feature-login-page`). It writes `build-info.json` (branch, commit, pull request number and time) and syncs `apps/frontend` to `s3://<bucket>/<deployment-name>/`. Then it comments the preview URL on the pull request.
2. **Route.** A wildcard DNS record (`*.example.com`) and a wildcard ACM certificate point every subdomain at one CloudFront distribution. On each origin request, a Lambda@Edge function reads the `Host` header and sets the S3 origin path to `/<subdomain>`, so `feature-login-page.example.com` serves the files under `feature-login-page/`. `Host` is part of the cache key, so previews never share cached responses.
3. **Clean up.** When the pull request is closed or merged, the `Clean up` workflow deletes that prefix from the bucket.

The bucket is private. CloudFront reads it through Origin Access Control, and the bucket policy only allows that one distribution. Every request first passes an AWS WAF web ACL with the AWS managed rule groups and a per-IP rate limit.

## Repository layout

| Path | Contents |
|---|---|
| `apps/frontend/` | The demo site: `index.html`, `main.js`, `style.css`. It shows which preview you're on and the build info CI writes next to it. |
| `infra/` | Terraform root module. Inputs are documented in [`infra/README.md`](infra/README.md). |
| `infra/modules/` | One module per concern: `s3_bucket`, `s3_bucket_policy`, `cloudfront`, `lambda_edge`, `waf`, `acm`, `route53`. Each has its own README. |
| `.github/workflows/ci.yml` | Deploys the preview and comments its URL on the pull request. |
| `.github/workflows/cleanup.yaml` | Deletes the preview when the pull request closes. |
| `.github/workflows/infra.yml` | Runs `terraform validate` and `plan`, then `apply` on `main`. Manual-only for now, because the AWS environment is torn down; the file explains how to re-enable the automatic triggers. |
| `.github/workflows/lint.yml` | TFLint on the Terraform code, ShellCheck on the scripts, the tests in `tests/`, and a syntax check of the JavaScript. Runs on every push and pull request, with no AWS credentials. |
| `.tflint.hcl` | TFLint configuration. It uses the bundled Terraform ruleset, so there are no plugins to download. |
| `.github/scripts/deployment-name.sh` | Turns a branch name into a valid subdomain label. Shared by both preview workflows. |
| `tests/deployment-name.test.sh` | Tests for `deployment-name.sh`: common branch names, shell metacharacters, the 63-character limit and the known name collisions. Run it with `bash tests/deployment-name.test.sh`; it needs only Bash. |

## Setting it up

**Prerequisites**
- An AWS account with a Route 53 hosted zone for your domain. The stack doesn't create the hosted zone.
- Terraform, with the AWS provider pinned to `5.66.0` in `infra/providers.tf`.
- For the workflows: GitHub Actions authenticating to AWS with OIDC. Follow AWS's guide, [Use IAM roles to connect GitHub Actions to actions in AWS](https://aws.amazon.com/blogs/security/use-iam-roles-to-connect-github-actions-to-actions-in-aws/).

**Provision the infrastructure**
1. `infra/providers.tf` configures a remote S3 backend for the author's account. Remove that `backend "s3"` block, or point it at your own state bucket.
2. Create `infra/terraform.tfvars`:
   ```hcl
   project_name   = "ephemeral-frontends"
   project_domain = "*.example.com"
   hosted_zone_id = "Z0123456789ABCDEFGHIJ"
   ```
3. Run `terraform init` and `terraform apply` from `infra/`.

**Configure the workflows** with these repository secrets:

| Secret | Used by | Value |
|---|---|---|
| `AWS_ROLE` | all workflows | ARN of the IAM role GitHub Actions assumes |
| `AWS_REGION` | all workflows | `us-east-1` |
| `S3_BUCKET_NAME` | CI, cleanup | `<project_name>-bucket` |
| `APP_BASE_DOMAIN` | CI | The domain without the wildcard, for example `example.com` |
| `TF_PROJECT_NAME`, `TF_PROJECT_DOMAIN`, `TF_HOSTED_ZONE_ID` | infra | The same values as `terraform.tfvars` |

**Try it locally.** Serve `apps/frontend` with any static file server, for example `python3 -m http.server -d apps/frontend`. Chrome and Firefox resolve `*.localhost` to your machine, so `http://my-branch.localhost:8000/` shows the page as the `my-branch` preview would.

## Limitations

- **Branch names become subdomains.** They're lowercased, every character outside `a-z`, `0-9` and `-` becomes `-`, and the result is cut to 63 characters. Two branches that differ only in those characters, such as `feature/a_b` and `feature/a-b`, share one preview.
- **Objects expire.** The bucket's lifecycle rule expires objects `bucket_objects_expiration_days` days after upload (default 7). A preview that isn't redeployed in that time stops serving.
- **Changes can take up to two minutes to appear.** The cache policy caches responses for 60 to 120 seconds.
- **Static sites only.** Previews serve files from S3; there is no server-side rendering or API.
- **Single region.** CloudFront certificates, the WAF and Lambda@Edge all require `us-east-1`.

## Background

This started as a hands-on project for my postgraduate degree in Cloud Computing at XP Educação, and it is independent of any employer.

The AWS environment built for the project has since been torn down, so there is no live demo. To see a preview, deploy the stack to your own account, or open the demo page locally as described above.

## License

[MIT](LICENSE)
