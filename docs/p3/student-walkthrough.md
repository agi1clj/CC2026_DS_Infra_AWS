# P3 — Student Walkthrough (AWS: Cognito with Terraform)

You add login and user management to the app. Amazon Cognito signs users in. The backend reads their claims and returns only the data they may see. Terraform builds the Cognito part end to end. About 60 minutes.

**Prerequisite:** P1 and P2 work (app deployed, gold files in S3). Replace `<github-user>` and `<LastName>_<FirstName>` as in the [P1 walkthrough](../p1/student-walkthrough.md). Run `export AWS_PROFILE=cc2026` in every new terminal.

> Azure track? The apps run on Azure, but Cognito stays in AWS. Use the [Azure P3 walkthrough](https://github.com/agi1clj/CC2026_DS_Infra/blob/main/docs/p3/student-walkthrough.md): you create the same user pool by hand in the AWS console. The code you write in the Apps repo is the same.

## What is provided and what you build

| Part | Who |
|---|---|
| Cognito user pool, app client, hosted login, group `admin`, users `admin@test.com` and `test@test.com`, wiring to the containers | **Provided** (Terraform module `cognito`) |
| Login in the frontend, JWT check and device filter in the backend, `/api/profile` | **You build it** (Apps repository, `docs/p3/challenge.md`) |

## How it works

Terms: **IdP** (identity provider) is the service that signs users in. **OIDC** is the login protocol on top of OAuth 2. **JWT** is a signed token with **claims** (facts about the user). **PKCE** protects the login of an app that has no secret (a browser app). **Hosted UI** is the login page that Cognito serves.

```text
browser --1 redirect--> Cognito hosted UI (login)
browser <--2 code------ Cognito
browser --3 code + PKCE verifier--> Cognito --> ID token (JWT)
browser --4 Authorization: Bearer <ID token>--> CloudFront --> backend
backend --5 public keys (JWKS)--> Cognito, checks signature, issuer, audience, expiry
backend --6 reads claims--> admin: all devices, user: device from the claim
```

| Claim in the ID token | Meaning |
|---|---|
| `iss` | The user pool URL. The backend accepts only your pool |
| `aud` | The app client ID. The backend accepts only your client |
| `cognito:groups` | Groups of the user. `admin` = all devices |
| `custom:deviceId` | Custom attribute of the user, for example `device-001` |

| User | Group | `custom:deviceId` | Sees |
|---|---|---|---|
| `admin@test.com` | `admin` | none | all devices |
| `test@test.com` | none | `device-001` | only `device-001` |

The backend never trusts a device ID that the client sends. It uses the claim only.

## 1. Get the P3 code

The P3 changes are a pull request (PR) in the template repo. In your Infra repo, on `main`:

```bash
cd CC2026_<LastName>_<FirstName>_Infra_AWS
git checkout main
gh pr diff 2 --repo agi1clj/CC2026_DS_Infra_AWS | git apply
git add -A && git commit -m "feat(p3): add Cognito" && git push
```

`git apply` reports an error? You changed a file that the PR also changes. Nothing was applied. Ask the instructor. The P1 roles already cover Cognito (`PowerUserAccess`), so do not run `bootstrap.sh` again.

## 2. Look at the module

Open `terraform/modules/cognito/main.tf` and find:

| Resource | Why |
|---|---|
| `aws_cognito_user_pool` | The user directory. Sign-in with the email. `allow_admin_create_user_only`: nobody can register alone |
| `schema { name = "deviceId" }` | The custom attribute. It becomes the claim `custom:deviceId` |
| `aws_cognito_user_pool_domain` | The address of the hosted login page |
| `aws_cognito_user_group` | The group `admin` |
| `aws_cognito_user_pool_client` | The app that may log in: code flow, no secret, `callback_urls` = your CloudFront URL |
| `aws_cognito_user` + `aws_cognito_user_in_group` | The two users and the admin membership |

In `terraform/environments/dev/main.tf` find `module "cognito"` and the three new environment properties of `module "beanstalk"`: `COGNITO_ISSUER`, `COGNITO_CLIENT_ID` and `COGNITO_DOMAIN`. Both containers receive them. They are public values, not secrets.

## 3. Set the password and deploy

The password of both users is a secret. Choose one with 8 or more characters: upper case, lower case, a digit and a symbol. Terraform stores it in its state (the state bucket is private).

```bash
gh secret set DEMO_USER_PASSWORD --repo <github-user>/CC2026_<LastName>_<FirstName>_Infra_AWS
```

Start a manual run with **Apply** ticked (5-10 minutes; Beanstalk restarts for the new variables):

```bash
gh workflow run terraform --repo <github-user>/CC2026_<LastName>_<FirstName>_Infra_AWS -f apply=true
gh run watch --repo <github-user>/CC2026_<LastName>_<FirstName>_Infra_AWS
```

The run summary lists the **Terraform outputs**: `cognito_user_pool_id`, `cognito_client_id`, `cognito_issuer` and `cognito_hosted_ui_url`.

## 4. Check Cognito (console)

Observe only. Do not edit in the console: the next Terraform run overwrites it.

1. **Amazon Cognito → User pools →** `...-users`. Check **Users**: two users, status **Confirmed**.
2. **Groups**: `admin` has one member, `admin@test.com`.
3. Open `test@test.com`: attribute `custom:deviceId` is `device-001`.
4. **App clients →** `...-spa`: the **Callback URL** is your CloudFront URL with `/` at the end.
5. Open `<cognito_issuer>/.well-known/openid-configuration` in the browser. The backend uses `jwks_uri` from this document to get the signing keys.

## 5. Build the Apps part

Get the brief and the hints. In your Apps repo, on `main`:

```bash
git checkout main
gh pr diff 2 --repo agi1clj/CC2026_DS_Applications | git apply
git add -A && git commit -m "feat(p3): add the challenge brief"
```

Open `docs/p3/challenge.md` and implement the backend and the frontend. Push to `main`: the `deploy-aws` workflow deploys. Local test: copy the three Terraform outputs to `.env` and run `docker compose up --build`.

## 6. Test the flows

| Flow | Expected |
|---|---|
| Open the app, not signed in | Sign-in button, no data |
| Sign in as `admin@test.com` | Role `admin`, data of all devices |
| Sign out, sign in as `test@test.com` | Role `user`, device `device-001`, only its data |
| `curl <app url>/api/data` | 401 |
| `curl -H "Authorization: Bearer <user token>" "<app url>/api/data?device_id=device-002"` | 403 |

## 7. Logs

The backend writes a WARNING line for every failed login check (wrong audience, expired token, no device claim). Elastic Beanstalk keeps the container logs: **Elastic Beanstalk → your environment → Logs → Request logs → Last 100 lines**, or enable log streaming to CloudWatch (**Configuration → Updates, monitoring, and logging**). For a counter of 401 and 403 responses, search the Nginx access log in the same bundle (`proxy/`).

## Troubleshooting

| Symptom | Fix |
|---|---|
| `redirect_mismatch` at the login page | The app URL is not in `callback_urls`. Check the trailing `/` and `https` |
| `terraform` run fails: password does not conform to policy | Set a stronger `DEMO_USER_PASSWORD` and run again |
| Login works, API gives 401 | Wrong `COGNITO_CLIENT_ID`, or the frontend sent the access token. Send the **ID token** |
| API gives 503 `Authentication is not configured` | The container has no `COGNITO_*` variables. Check the Beanstalk configuration and wait for the restart |
| User gets 403 on everything | The user has no `custom:deviceId`. Check the user in the console |

Clean up: `./scripts/cleanup.sh` removes the user pool too.
