
# Nomad Canary Deployment and Automatic Rollback Lab

## Project Overview

This DevOps internship project demonstrates how to deploy
an NGINX application through HashiCorp Nomad, test a new
version using canary deployment, and automatically roll
back when health checks fail.

## Week 1 Progress

- Created Version 1 stable NGINX application.
- Configured the /health endpoint.
- Built Docker image: nomad-canary:v1.
- Started the application on localhost:18081.
- Confirmed HTTP 200 OK and Docker health status: healthy.

## Next Steps

- Configure GitHub Actions CI/CD.
- Publish images to a lab container registry.
- Implement Nomad canary deployment.
- Demonstrate automatic rollback.
- Prepare a recovery runbook.
