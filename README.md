
# Nomad Canary Deployment and Automatic Rollback Lab

## Project Overview

This DevOps internship project demonstrates how to deploy an NGINX application using HashiCorp Nomad, monitor application health through Consul, and automatically roll back when a faulty canary deployment fails.

The project was developed and tested in an isolated Ubuntu WSL environment.

## Technologies Used

- Docker – Container image building and execution
- HashiCorp Nomad – Application deployment and scheduling
- HashiCorp Consul – Service registration and health checks
- Git and GitHub – Source code and version control
- GitHub Actions – Continuous integration and image publishing
- Bash – Deployment automation and verification

## Project Achievements

- [x] Created a stable NGINX application with a `/health` endpoint.
- [x] Built and published Docker images to GitHub Container Registry (GHCR).
- [x] Created and validated a Nomad job specification.
- [x] Deployed the application successfully through Nomad.
- [x] Configured Consul HTTP health checks.
- [x] Demonstrated automatic promotion of a healthy canary.
- [x] Built a deliberately faulty application returning HTTP 503.
- [x] Demonstrated automatic rollback after a failed canary deployment.
- [x] Confirmed the deployment verification script returns a nonzero exit code when deployment fails.
- [x] Added automated deployment-script tests to GitHub Actions.
- [x] Created deployment evidence and a recovery runbook.

## Project Structure

- `app/` – Stable NGINX application and Dockerfile
- `nomad/` – Nomad job specification
- `experiments/broken-health/` – Deliberately faulty application configuration
- `scripts/deploy-and-verify.sh` – Deployment and verification script
- `tests/test-deploy-script.sh` – Automated tests using simulated Nomad responses
- `.github/workflows/ci.yml` – GitHub Actions workflow
- `docs/runbook.md` – Deployment, troubleshooting and recovery instructions
- `docs/screenshots/` – Screenshots of deployment results
- `docs/evidence/` – Saved terminal evidence

## Prerequisites

Ensure Docker, Nomad and Consul are installed and running.

Check the Nomad client:

```bash
nomad node status
```

Check Consul:

```bash
consul members
```

The Nomad client should report `ready`.

## Deploy the Stable Application

Validate the Nomad job:

```bash
nomad job validate -var="image_tag=be537d5c6fe8eafc5bd294b4d9c9aefcecc0658a" nomad/canary.nomad.hcl
```

Deploy the stable Docker image:

```bash
./scripts/deploy-and-verify.sh 1916bc929a4ad902310a78d3be1ba540cff9b12d
```

Check the running job:

```bash
nomad job status nomad-canary-demo
```

## Automatic Rollback Experiment

The faulty image is designed to return HTTP 503 from its `/health` endpoint.

Build the faulty Docker image:

```bash
docker build -t nomad-canary:broken-v2 -f experiments/broken-health/Dockerfile .
```

Tag it for use by the local Nomad lab:

```bash
docker tag nomad-canary:broken-v2 ghcr.io/eghareabuwa-arch/nomad-canary-lab:broken-v2
```

Run the faulty deployment:

```bash
./scripts/deploy-and-verify.sh broken-v2
```

Check the command's exit code immediately:

```bash
echo $?
```

During testing, Nomad rejected the unhealthy canary and automatically reverted to the stable job configuration. The deployment script returned exit code `1`, correctly identifying the attempted release as failed.

## Verified Test Results

**Test date:** December 9, 2026

- Faulty deployment: `be9eb366` – Failed
- Automatic rollback deployment: `401054bf` – Successful
- Stable allocation after rollback: Healthy
- Deployment verification script exit code: `1`

The test demonstrated automatic recovery without manually issuing a rollback command.

## GitHub Actions

The workflow automatically:

1. Checks the Bash deployment script.
2. Tests simulated successful and failed deployment responses.
3. Builds the NGINX Docker image.
4. Checks the application's health endpoint.
5. Publishes images to GHCR on pushes to `main`.

The automated tests passed in GitHub Actions on December 10, 2026.

**Current CI/CD status:** GitHub Actions includes simulated deployment-script tests and real Nomad deployment and automatic rollback tests on an isolated GitHub-hosted runner. These tests do not connect to the local WSL Nomad server. Main-branch GHCR publishing and deployment were verified on my Ubuntu VM on 16 December 2026.

## Evidence

Deployment evidence is available in `docs/screenshots/`.

- `01-nomad-v1-healthy.png` – Healthy stable application
- `02-failed-canary.png` – Failed canary deployment
- `03-automatic-rollback.png` – Successful automatic rollback
- `04-pipeline-failure-detection.png` – Nonzero script exit code after deployment failure
- `05-github-actions-tests-passed.png` – Successful GitHub Actions tests

## Runbook

See [Deployment and Automatic Rollback Runbook](docs/runbook.md) for detailed deployment instructions, health verification, troubleshooting and recovery procedures.

## Remaining Work

- Main-branch GHCR publishing and deployment: completed.
- Manual rollback duration measured on 15 December 2026: 13 seconds.
- Complete the final mentor review.

## Safety

This project is a development laboratory. Do not expose the local Nomad API publicly or commit credentials and other secrets to GitHub.

## Manual Rollback Experiment — 10 December 2026

A healthy Version 2 image (`manual-v2`) was deployed
through Nomad canary deployment and automatically promoted.

Manual rollback was initiated with:

`nomad job revert nomad-canary-demo 0`

Results:
- Rollback deployment: fd7d6b2f
- Restored Nomad job version: 2
- Restored application: Version 1 - Stable
- Running allocation: b031bb5d
- Deployment health: Healthy
- Homepage verification: Version 1 - Stable
- HTTP health verification: 200 OK
- Task restarts: 0

Manual rollback completed successfully.

## One-Command Rollback Reproduction

In a prepared local sandbox with Docker, Nomad,
Consul, curl and jq available, run:

`./scripts/reproduce-lab.sh`

This builds a healthy application, deploys it, introduces
a broken canary, and verifies automatic recovery.

Verified on 11 December 2026:
- Healthy baseline deployment: PASS
- Deliberately broken canary: Rejected
- Automatic rollback: PASS
- Restored application: Healthy
- End-to-end experiment duration: 325 seconds

This timing includes failure detection and recovery
verification. It is not the isolated rollback duration.

The script uses a unique Nomad job ID to avoid
replacing the existing demonstration service.

## GitHub Actions Deployment Results

I completed the deployment tests on 16 December 2026.

### Successful deployment to my Ubuntu VM

[Green GitHub Actions run](https://github.com/eghareabuwa-arch/nomad-canary-lab/actions/runs/49798299740)

After merging PR #1, GitHub Actions built and published
the SHA-tagged image and deployed it to my Ubuntu VM
through the self-hosted runner.

Result:
- Deployment successful
- Nomad job version 5
- Two healthy NGINX instances
- Two passing Consul checks

### Failed-release test

[Red GitHub Actions run](https://github.com/eghareabuwa-arch/nomad-canary-lab/actions/runs/48785733413)

This earlier test ran in an isolated GitHub Actions lab.
The faulty release returned exit code 1, and the
recovery check confirmed that Nomad restored the
stable application.

### Recovery times measured on my VM

- Automatic rollback: 312 seconds overall
- Manual revert: 13 seconds after issuing the command

The automatic measurement includes failure detection.
The manual measurement covers the revert operation.

See [the runbook](docs/runbook.md) for the test details.


## Updated Deployment Settings - 22 December 2026

Following supervisor feedback, I made these changes:

| Setting | Previous | Updated |
|---|---|---|
| Health check interval | 10s | 5s |
| Healthy deadline | 2m | 45s |
| Progress deadline | 5m | 2m |

I tested the updated configuration using an invalid
Docker image tag. Nomad failed the deployment after
120 seconds and completed automatic recovery 12
seconds later.

- Failed deployment: `1880d6ea`
- Recovery deployment: `5de4227c`
- Total observed recovery time: 132 seconds
- Final job version: 9 (stable)
- Healthy allocations: 2/2
- Manual intervention: None

The original SHA-tagged image was restored successfully.
Continuous HTTP availability during the failure was
not measured.
