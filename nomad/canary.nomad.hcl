
variable "image_tag" {
  type    = string
}

job "nomad-canary-demo" {
  datacenters = ["dc1"]
  type        = "service"

  group "nginx" {
  count = 2

  shutdown_delay = "5s"

    # Choose an available host port and map it to 8080
    network {
      port "http" {
        to = 8080
      }
    }

    # Rules for safe application updates
    update {
      max_parallel     = 1
      canary           = 1
      auto_promote     = true
      auto_revert      = true
      health_check     = "checks"
      min_healthy_time = "10s"
      healthy_deadline = "45s"
      progress_deadline = "2m"
    }

    # Register the service with Consul
    service {
      name     = "nomad-canary-demo"
      port     = "http"
      provider = "consul"

      check {
        name     = "nginx-health"
        type     = "http"
        path     = "/health"
        interval = "5s"
        timeout  = "2s"
      }
    }

    task "nginx" {
      driver = "docker"

      config {
        image = "ghcr.io/eghareabuwa-arch/nomad-canary-lab:${var.image_tag}"
        ports = ["http"]
      }

      resources {
        cpu    = 100
        memory = 64
      }
    }
  }
}
