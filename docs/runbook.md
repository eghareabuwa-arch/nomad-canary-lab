# Nomad Canary Deployment and Automatic Rollback Runbook

## 1. Purpose

This runbook explains how to deploy the NGINX demonstration application using HashiCorp Nomad, monitor its health through Consul, and verify automatic rollback when a faulty canary deployment fails.

The project was developed in an isolated Ubuntu WSL laboratory environment.

## 2. Tools Used

- Docker: Builds and runs application containers.
- HashiCorp Nomad: Schedules application deployments and manages updates.
- HashiCorp Consul: Provides service registration and health checks.
- Git and GitHub: Manage source code and deployment history.
- GitHub Actions: Builds, tests and publishes Docker images, and tests deployment-script behaviour.
- Bash: Automates deployment verification.

## 3. Prerequisites

Before deployment:

1. Ensure Docker is running.
2. Ensure the Nomad server and client are available.
3. Ensure Consul is running.
4. Confirm the Nomad client reports `ready`.
5. Confirm the application Docker image is available.

Useful commands:

- `docker info`
- `nomad node status`
- `consul members`
- `nomad job status`

**Note:** This laboratory uses Nomad development mode. Its cluster state may be lost when the agent restarts. Job configurations must therefore remain saved in Git.

## 4. Deploy the Stable Application

The Nomad job specification is located at:

`nomad/canary.nomad.hcl`

Validate the configuration:

`nomad job validate nomad/canary.nomad.hcl`

Preview the deployment:

`nomad job plan -var="image_tag=1916bc929a4ad902310a78d3be1ba540cff9b12d" nomad/canary.nomad.hcl`

Deploy the stable Docker image:

`./scripts/deploy-and-verify.sh 1916bc929a4ad902310a78d3be1ba540cff9b12d`

Confirm the job is running:

`nomad job status nomad-canary-demo`

The deployment should report one healthy allocation.

## 5. Verify Application Health

Check the Nomad allocation:

`nomad job status nomad-canary-demo`

Check Consul health:

`curl http://127.0.0.1:8500/v1/health/checks/nomad-canary-demo`

The service health check should report `passing`.

The stable application's `/health` endpoint returns HTTP 200. Nomad may assign a dynamic host port, which can be identified using `nomad alloc status`.

## 6. Canary Deployment Configuration

The Nomad job uses the following update settings:

- `canary = 1`: Starts one new canary allocation.
- `max_parallel = 1`: Limits the number of allocations updated simultaneously.
- `auto_promote = true`: Automatically promotes a healthy canary.
- `auto_revert = true`: Reverts to the last stable job specification when a deployment fails.
- `health_check = "checks"`: Uses configured health checks to evaluate deployment health.
- `progress_deadline = "5m"`: Sets the maximum time allowed for deployment progress.

## 7. Test a Faulty Canary

The deliberately faulty application is defined in:

`experiments/broken-health/`

Its NGINX health endpoint returns HTTP 503 instead of HTTP 200.

Build the faulty image:

`docker build -t nomad-canary:broken-v2 -f experiments/broken-health/Dockerfile .`

Tag the image for the local Nomad lab:

`docker tag nomad-canary:broken-v2 ghcr.io/eghareabuwa-arch/nomad-canary-lab:broken-v2`

Deploy and verify:

`./scripts/deploy-and-verify.sh broken-v2`

The faulty deployment should fail its health checks. Nomad should reject the canary and automatically revert to the stable job configuration.

The command should return a nonzero exit code, indicating that the attempted release failed even if automatic recovery succeeds.

## 8. Actual Rollback Test Results

**Test date:** December 9, 2026

First rollback experiment:

- Failed deployment: `3fd5f4b5`
- Successful automatic recovery: `8e290dbf`

Deployment verification script experiment:

- Failed deployment: `be9eb366`
- Successful automatic recovery: `401054bf`
- Deployment script exit code: `1`

During the second experiment, the failed deployment recorded three unhealthy allocation placements. Nomad reverted automatically to the previous stable job configuration.

The stable application remained available, and the recovery deployment reported one healthy allocation.

## 9. Troubleshooting and Manual Recovery

If the deployment fails:

1. Inspect `nomad job status nomad-canary-demo`.
2. Examine the deployment status and allocation events.
3. Check Consul health status.
4. Confirm the configured Docker image tag.
5. Review Nomad task logs and deployment events.

If automatic recovery fails, an engineer should identify the last known stable job version and, after reviewing the impact, use Nomad's manual job-revert procedure.

Manual recovery is a separate controlled operation and was not required during the successful automatic rollback experiment.

## 10. CI/CD Verification

The GitHub Actions workflow is located at:

`.github/workflows/ci.yml`

The workflow:

1. Checks the deployment Bash script.
2. Tests simulated successful and failed Nomad deployments.
3. Builds the NGINX Docker image.
4. Verifies the health endpoint.
5. Publishes images to GHCR on pushes to `main`.

The automated deployment-script tests passed in GitHub Actions on December 10, 2026.

**CI/CD verification:** GitHub Actions now runs real Nomad deployment, automatic rollback and failed-release detection tests in an isolated GitHub-hosted laboratory. Simulated deployment-script tests are retained. The GitHub-hosted environment is separate from the local WSL Nomad server. Main-branch published-image deployment remains unverified.

## 11. Evidence and Acceptance Checklist

Evidence is stored in `docs/screenshots/` and `docs/evidence/`.

- [x] Healthy application deployed successfully.
- [x] Consul health checks verified.
- [x] Healthy canary automatically promoted.
- [x] Faulty canary rejected.
- [x] Automatic rollback demonstrated.
- [x] Stable Docker image configuration restored.
- [x] Deployment verification script returned a nonzero exit code on failure.
- [x] Simulated deployment tests passed in GitHub Actions.
- [x] Real Nomad deployment and automatic rollback verified on an isolated GitHub-hosted runner.
- [ ] Published GHCR image deployment on `main` verified after approved integration.
- [x] Manual rollback procedure independently exercised.
- [ ] Final mentor review completed.

## 12. Safety Notes

This project is a development laboratory, not a production deployment.

Do not commit credentials, Nomad snapshots or access tokens to GitHub. Do not expose the local Nomad API publicly.

Any production deployment should use authenticated access, protected environments, appropriate infrastructure and reviewed deployment controls.
## Manual Rollback Verification — 10 December 2026

Command executed:

`nomad job revert nomad-canary-demo 0`

Nomad successfully restored the original stable
application configuration as job version 2.

Deployment ID: fd7d6b2f
Allocation ID: b031bb5d

Final verification:
- Application Version 1 restored
- Homepage displayed Version 1 - Stable
- /health returned HTTP 200 OK
- Deployment reported healthy
- Zero task restarts

Result: PASS

## CI/CD Rollback Verification — 11 December 2026

An isolated GitHub Actions laboratory successfully
built and deployed a healthy NGINX application using
HashiCorp Nomad and Consul.

A deliberately broken canary was then submitted.

Results:
- Healthy baseline deployment: PASS
- Broken canary rejection: PASS
- Automatic recovery verification: PASS
- Restored job health: PASS
- Failed-release CI exit status: 1
- Recovery verification after failed release: PASS
- Overall release-failure workflow: FAILED AS EXPECTED

A separate automated rollback experiment recorded
313 seconds from the initial bad deployment attempt
to verified recovery. This includes failure detection
and recovery verification, not only rollback execution.

The automatic rollback and CI failure-reporting
acceptance criteria have been demonstrated in
the isolated GitHub Actions laboratory.

Engineering review checklist:
docs/nomad-update-review-checklist.md

Remaining verification:
- Record independently measured manual rollback duration.
- Verify the complete main-branch image publishing and
  deployment path after approved integration.
- Confirm reproducible lab setup and mentor review.
