# Nomad Job Update and Rollback Review Checklist

Job ID: nomad-canary-demo
Environment: Ubuntu VM (Nomad-DevOps-Lab)
Review date: 22 December 2026
Reviewer: Self-review; supervisor approval pending

## 1. Update Strategy

- [x] count = 2
  Reason: I used two instances so the old application would
  remain available while I tested a new version.

- [x] canary = 1
  Reason: I wanted to test one new instance first, rather
  than change both running instances at once.

- [x] max_parallel = 1
  Reason: I wanted Nomad to update only one existing
  instance at a time after the canary passed.

- [x] auto_revert = true
  Reason: If the deployment failed, Nomad would return
  to the last working job configuration.

- [x] auto_promote = true
  Reason: I wanted Nomad to continue the rollout
  automatically if the canary passed its health checks.

- [x] Update settings reviewed.
  The update block is defined in the nginx task group.
  The manual test used a temporary file with
  auto_revert = false. The main job file was not changed.

- [x] A stable job version was available.
  Version 2 was used for the manual revert test.

## 2. Health Checks and Deadlines

- [x] health_check = "checks"
  Reason: A container can be running but still have a
  problem. I wanted Nomad to check the application's
  health before accepting the new version.

- [x] Consul service registration configured.
  Service name: nomad-canary-demo
  Reason: Consul checks whether the application is healthy.

- [x] HTTP health check configured.
  Path: /health
  Interval: 5s
  Timeout: 2s
  Reason: I reduced the interval from 10 seconds to 5 seconds
  so that application health is checked more frequently.

- [x] Healthy and faulty responses tested.
  Healthy application: HTTP 200
  Faulty application: HTTP 503
  The faulty version did not pass the health check.

- [x] min_healthy_time = 10s
  Reason: I wanted the new instance to remain healthy for
  a short period before Nomad accepted it.

- [x] healthy_deadline = 45s
  Reason: I reduced the deadline from two minutes to
  45 seconds to identify unhealthy allocations sooner.

- [x] progress_deadline = 2m
  Reason: I reduced the deadline from five minutes to
  two minutes so Nomad can fail a stalled deployment sooner.

## 3. Deployment Safety

- [x] Nomad job validation passed.

- [x] nomad job plan reviewed.
  Result: 1 canary, 2 existing instances unchanged.

- [x] Stable Docker image used a Git commit SHA tag.
  Tag: 1916bc929a4ad902310a78d3be1ba540cff9b12d
  Reason: I wanted to identify the exact release I deployed.
  The broken-v2 local tag was used only for the lab test.

- [x] Resources checked before deployment.
  CPU per instance: 100 MHz
  Memory per instance: 64 MiB
  The VM had enough scheduled capacity for the canary.

- [x] Existing healthy allocations stayed running.
  Allocation IDs:
  0ef4e225
  b412272e

- [x] Deployment results checked.
  The faulty canary failed.
  The stable application remained running.

- [x] Deployment verification script tested.
  All five local script tests passed.
  The earlier isolated GitHub Actions failure test also
  returned a nonzero status as expected.

- [x] Real deployment on push to main verified.
  GitHub Actions run #30 deployed the SHA-tagged image
  to my Ubuntu VM. Two instances passed their checks.

## 4. Recovery Readiness

- [x] Automatic rollback tested.

  Test date: 15 December 2026
  Failed deployment: bf994137
  Recovery deployment: 89e23805

  Faulty deployment started: 14:07:25 UTC
  Deployment failed: 14:12:25 UTC
  Recovery completed: 14:12:37 UTC

  Failure detection: 300 seconds
  Recovery after failure: 12 seconds
  Total observed time: 312 seconds

- [x] Manual revert tested.

  Test date: 15 December 2026
  Faulty job version: 3
  Stable version selected: 2
  Command: nomad job revert nomad-canary-demo 2
  Recovery deployment: 828e5eb6
  New job version: 4

  Manual revert started: 15:16:59 UTC
  Deployment successful: 15:17:12 UTC
  Manual revert time: 13 seconds

  This measures the time after I issued the revert
  command, not the earlier failure detection period.

- [x] Stable application checked after recovery.
  Two instances running, two healthy, zero unhealthy.

- [x] Manual recovery command documented and tested.

- [ ] Deployment screenshots and run links added to
  the final submission.

- [ ] Supervisor review completed.

## 5. Updated Rollback Test - 22 December 2026

- [x] Updated configuration validated and deployed.
- [x] Both existing allocations were healthy before testing.
- [x] Invalid image tag used to simulate a failed deployment.
- [x] Automatic rollback completed without manual intervention.
- [x] Original image restored.
- [x] Recovery job version confirmed stable.

Failed deployment: 1880d6ea
Recovery deployment: 5de4227c

Stable version before test: 7
Failed version: 8
Recovered version: 9

Deployment started: 12:29:35 UTC
Failure detected: 12:31:35 UTC
Recovery completed: 12:31:47 UTC

Failure detection: 120 seconds
Recovery after failure: 12 seconds
Total observed recovery time: 132 seconds

Original allocation IDs: b053adf1 and f7e6c208
Final health: 2 healthy, 0 unhealthy

The previous five-minute failure detection time was
reduced to two minutes. Nomad automatically restored
the stable configuration.

This test used an invalid image tag. Continuous HTTP
availability during the failure was not measured.

## 6. Review Decision

- [ ] Approved
- [x] Changes required
- [ ] Not applicable

Findings:
The two-instance deployment worked. The broken canary
failed its health checks, and automatic rollback restored
the stable job. I also tested a manual revert, which
completed in 13 seconds.

Required actions:
The runner and main-branch deployment are working.
The green and red workflow links have been recorded.
I still need Nyoman's final review and approval.

Reviewer approval: Pending supervisor review.

## Useful Commands

nomad job status nomad-canary-demo
nomad job deployments nomad-canary-demo
nomad job allocs nomad-canary-demo
nomad job history nomad-canary-demo
nomad job revert nomad-canary-demo VERSION

This is a development lab checklist, not production
deployment approval.
