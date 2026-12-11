# Nomad Job Update and Rollback Review Checklist

Purpose: Help engineers assess the safety of Nomad
deployments before applying changes.

Job ID:
Environment:
Reviewer:
Review date:

## 1. Update Strategy

- [ ] Job and task-group update settings inspected.
- [ ] Effective settings and inheritance confirmed.
- [ ] `canary` count is appropriate for the service.
- [ ] `max_parallel` limits replacement risk.
- [ ] `auto_revert = true` where automatic recovery is required.
- [ ] `auto_promote` behaviour is understood and approved.
- [ ] A previously healthy stable job version exists.

## 2. Health Checks and Deadlines

- [ ] `health_check = "checks"` where service checks are required.
- [ ] Consul service registration is configured correctly.
- [ ] HTTP health endpoint returns success when healthy.
- [ ] Health checks fail when application behaviour is broken.
- [ ] `min_healthy_time` allows adequate observation.
- [ ] `healthy_deadline` is appropriate for startup time.
- [ ] `progress_deadline` allows adequate rollout progress.
- [ ] Failure thresholds and check intervals are reviewed.

## 3. Deployment Safety

- [ ] Job specification validates successfully.
- [ ] `nomad job plan` reviewed before deployment.
- [ ] Image tag or digest identifies the intended release.
- [ ] Resources are sufficient for additional canary allocations.
- [ ] Existing healthy allocations are preserved during canary testing.
- [ ] Deployment is monitored until a terminal outcome.
- [ ] Failed rollout produces a nonzero CI exit status.

## 4. Recovery Readiness

- [ ] Automatic rollback tested in a sandbox.
- [ ] Stable application verified after recovery.
- [ ] Manual `nomad job revert` procedure documented.
- [ ] Recovery duration recorded.
- [ ] Deployment and allocation events retained as evidence.
- [ ] Escalation procedure and responsible engineer identified.

## 5. Review Decision

- [ ] Approved
- [ ] Changes required
- [ ] Not applicable (reason documented)

Findings:
Required actions:
Reviewer approval:

## Useful Inspection Commands

nomad job status JOB_ID
nomad job history JOB_ID
nomad job inspect -json JOB_ID
nomad deployment status DEPLOYMENT_ID
nomad alloc status ALLOCATION_ID

Replace placeholders with actual identifiers.

Production changes must be reviewed and applied by
authorised engineers. This checklist does not itself
approve a deployment.
