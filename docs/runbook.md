# Nomad Canary Deployment and Automatic Rollback Runbook

## 1. Purpose

This runbook explains how to deploy the NGINX demonstration application using HashiCorp Nomad, monitor its health through Consul, and verify automatic rollback when a faulty canary deployment fails.

I first tested this project in WSL Ubuntu. On 15 December 2026, I repeated the deployment and rollback tests on a separate Ubuntu Server VM in Hyper-V.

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

**Note:** The current VM runs Nomad and Consul as systemd services, with persistent data stored under `/var/lib/nomad` and `/var/lib/consul`. The earlier WSL lab used Nomad development mode.

## 4. Deploy the Stable Application

The Nomad job specification is located at:

`nomad/canary.nomad.hcl`

Validate the configuration:

`nomad job validate -var="image_tag=1916bc929a4ad902310a78d3be1ba540cff9b12d" nomad/canary.nomad.hcl`

Preview the deployment:

`nomad job plan -var="image_tag=1916bc929a4ad902310a78d3be1ba540cff9b12d" nomad/canary.nomad.hcl`

Deploy the stable Docker image:

`./scripts/deploy-and-verify.sh 1916bc929a4ad902310a78d3be1ba540cff9b12d`

Confirm the job is running:

`nomad job status nomad-canary-demo`

The current job uses two NGINX instances, so I expect two healthy allocations.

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
- `min_healthy_time = "10s"`: Requires an allocation to remain healthy before it is accepted.
- `healthy_deadline = "45s"`: Gives a new allocation time to become healthy.
- `progress_deadline = "2m"`: Fails the deployment if it does not make progress within two minutes.
- HTTP health check interval: 5s.
- HTTP health check timeout: 2s.

## 7. Test a Faulty Canary

The deliberately faulty application is defined in:

`experiments/broken-health/`

Its NGINX health endpoint returns HTTP 503 instead of HTTP 200.

Build the faulty image:

`docker build -t nomad-canary:broken-v2 -f experiments/broken-health/Dockerfile .`

For the failure test on the VM, I used a temporary Nomad job file pointing to `nomad-canary:broken-v2`. I checked the plan before running it. I did not change the main job file, which uses a Git commit SHA for the Docker image.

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

**CI/CD verification:** GitHub Actions now runs real Nomad deployment, automatic rollback and failed-release detection tests in an isolated GitHub-hosted laboratory. Simulated deployment-script tests are retained. The GitHub-hosted environment is separate from the local WSL Nomad server. Main-branch published-image deployment was verified on 16 December 2026 using my Ubuntu VM.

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

As of 11 December, remaining verification included:
- Record manual rollback duration (completed on 15 December: 13 seconds).
- Verify the complete main-branch image publishing and
  deployment path after approved integration.
- Confirm reproducible lab setup and mentor review.


## Hyper-V VM Rollback Tests — 15 December 2026

I repeated the tests on my Ubuntu Server VM. Docker,
Nomad and Consul were running as services.

The stable deployment used two NGINX instances and
the image tag:

`1916bc929a4ad902310a78d3be1ba540cff9b12d`

Both instances passed their health checks.

### Automatic rollback

I tested a faulty image that returned HTTP 503
from `/health`.

- Failed deployment: `bf994137`
- Recovery deployment: `89e23805`
- Faulty deployment started: 14:07:25 UTC
- Failure recorded: 14:12:25 UTC
- Recovery completed: 14:12:37 UTC

The deployment failed after the five-minute progress
deadline. Nomad then restored the stable job.

Total observed time: 312 seconds.
Time from recorded failure to recovery: 12 seconds.

The two original NGINX instances remained running.

### Manual revert

For the manual test, I used a temporary job file
with `auto_revert = false`.

The faulty deployment was job version 3. After it
failed, I manually reverted to stable version 2.

Command used:

`nomad job revert nomad-canary-demo 2`

- Recovery deployment: `828e5eb6`
- New job version: 4
- Manual revert started: 15:16:59 UTC
- Deployment successful: 15:17:12 UTC
- Measured manual revert time: 13 seconds

This 13-second measurement starts when I issued
the manual command. It does not include the time
spent waiting for the faulty deployment to fail.

After the revert, Nomad reported two healthy
instances and zero unhealthy instances.

### What I learned

I used `auto_revert = true` in the main job because
I wanted Nomad to restore the last working version
if an update failed.

I used `health_check = "checks"` because a container
can be running even when the application is unhealthy.

I kept two stable instances so the application
could remain available while Nomad tested the canary.

### Comparison with the earlier test

The GitHub Actions lab previously recorded 313 seconds
for an automatic rollback test.

The new VM recorded 312 seconds from the start of
the faulty deployment to successful recovery.

Both include the failure-detection period. The
13-second manual measurement covers only the
manual revert command and its successful completion.

### Remaining work

- Set up the self-hosted GitHub Actions runner.
- Test deployment to this VM on a push to main.
- Save the successful and failed-release run links.
- Submit the final evidence for supervisor review.

## Final GitHub Actions Evidence — 16 December 2026

### Successful deployment

GitHub Actions run #30 passed after I merged PR #1
into main.

Run link:
https://github.com/eghareabuwa-arch/nomad-canary-lab/actions/runs/49798299740

The workflow built the application, published the
SHA-tagged image, tested the Nomad deployment and
deployed it to my Ubuntu VM.

The self-hosted deployment reported:
- Job version: 5
- Healthy NGINX instances: 2/2
- Passing Consul checks: 2
- Deployment status: successful

### Failed-release evidence

An earlier isolated GitHub Actions lab test
reported a failed release correctly.

Run link:
https://github.com/eghareabuwa-arch/nomad-canary-lab/actions/runs/48785733413

The broken release returned exit code 1. A separate
recovery check confirmed that Nomad restored the
stable application.

This red run was an isolated lab test. It was not
a failed deployment on my self-hosted Ubuntu VM.

### Final review

The main-branch deployment worked on my Ubuntu VM.
Both rollback methods were tested separately.

Supervisor: Nyoman
Final supervisor review: Pending


## Updated Automatic Rollback Test - 22 December 2026

I reduced the deployment progress deadline from five
minutes to two minutes, the healthy deadline to 45
seconds, and the HTTP health check interval to five
seconds.

I first deployed the updated settings using the
currently running image. Both allocations were healthy.

I then planned a deployment using an invalid image tag:

`nomad job plan -var="image_tag=rollback-test-invalid-20261222" nomad/canary.nomad.hcl`

The plan showed one canary and two existing allocations
unchanged. I submitted the job using the check-index
command provided by Nomad.

### Recorded results

- Stable job version: 7
- Failed job version: 8
- Recovery job version: 9
- Failed deployment ID: 1880d6ea
- Recovery deployment ID: 5de4227c
- Failure detection: 120 seconds
- Recovery after failure: 12 seconds
- Total observed recovery time: 132 seconds
- Final allocation health: 2/2 healthy

The original image was restored automatically:

`be537d5c6fe8eafc5bd294b4d9c9aefcecc0658a`

I verified the result using:

- `nomad job status nomad-canary-demo`
- `nomad job inspect nomad-canary-demo`
- `nomad job history nomad-canary-demo`

Job version 9 was confirmed stable. No manual revert
command was needed.

This test verified rollback after an invalid image
deployment. Continuous HTTP availability was not
independently measured.
