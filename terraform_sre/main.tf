terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0.2"
    }
  }
}

provider "docker" {}

resource "docker_network" "sre_network" {
  name = "sre-net"
}

resource "docker_image" "postgres" {
  name = "postgres:17"
}

resource "docker_container" "postgres" {
  name  = "postgres"
  image = docker_image.postgres.name

  env = [
    "PGDATA=/var/lib/postgresql/data/pgdata",
    "POSTGRES_USER=postgres",
    "POSTGRES_PASSWORD=postgres",
    "POSTGRES_DB=project_db"
  ]

  volumes {
    host_path = abspath("${path.module}/postgres_data")
    container_path = "/var/lib/postgresql/data/pgdata"
  }

  ports {
    internal = 5432
    external = 5432
  }

  networks_advanced {
    name = docker_network.sre_network.name
  }
}

resource "docker_container" "prestart" {
  name  = "prestart"
  image = docker_image.backend.name
  depends_on = [
    docker_container.postgres
  ]
  command = ["bash", "scripts/prestart.sh"]
  networks_advanced {
    name = docker_network.sre_network.name
  }
}

# ------------------------
# Backend (FastAPI)
# ------------------------
resource "docker_image" "backend" {
  name = "project-backend"
  build {
    context    = "C:/AITU studying/2nd course/trimester3/sre/final/backend"
    dockerfile = "Dockerfile"
  }
}

resource "docker_container" "backend" {
  name  = "backend"
  image = docker_image.backend.name

  env = [
    "POSTGRES_SERVER=postgres",
    "POSTGRES_PORT=5432",
    "POSTGRES_USER=postgres",
    "POSTGRES_PASSWORD=postgres",
    "POSTGRES_DB=project_db",
    "ENVIRONMENT=local",                           
    "DOMAIN=localhost",
    "PROJECT_NAME=FastAPI App",                      
    "FIRST_SUPERUSER=admin@example.com",             
    "FIRST_SUPERUSER_PASSWORD=supersecret123"        
  ]

  ports {
    internal = 8000
    external = 8000
  }

  depends_on = [
    docker_container.postgres,
    docker_container.prestart
  ]

  networks_advanced {
    name = docker_network.sre_network.name
  }
}

resource "docker_image" "frontend" {
  name = "project-frontend"
  build {
    context    = abspath("${path.module}/../frontend")
    dockerfile = "Dockerfile"
    build_arg = {
      VITE_API_URL = "/api"
    }
  }
}

resource "docker_container" "frontend" {
  name  = "frontend"
  image = docker_image.frontend.name

  ports {
    internal = 80
    external = 5173   
  }

  depends_on = [
    docker_container.backend
  ]

  networks_advanced {
    name = docker_network.sre_network.name
  }
}


# ------------------------
# Prometheus
# ------------------------
resource "docker_image" "prometheus" {
  name = "prom/prometheus:latest"
}

resource "docker_container" "prometheus" {
  name  = "prometheus"
  image = docker_image.prometheus.name

  ports {
    internal = 9090
    external = 9090
  }

  volumes {
    host_path = abspath("${path.module}/../monitoring/prometheus")
    container_path = "/etc/prometheus"
  }

  command = ["--config.file=/etc/prometheus/prometheus.yml"]

  networks_advanced {
    name = docker_network.sre_network.name
  }
}

# ------------------------
# Grafana
# ------------------------
resource "docker_image" "grafana" {
  name = "grafana/grafana:latest"
}

resource "docker_container" "grafana" {
  name  = "grafana"
  image = docker_image.grafana.name

  env = [
    "GF_SECURITY_ADMIN_USER=admin",
    "GF_SECURITY_ADMIN_PASSWORD=admin"
  ]

  ports {
    internal = 3000
    external = 3000
  }

  volumes {
    host_path = abspath("${path.module}/../monitoring/grafana")
    container_path = "/var/lib/grafana"
  }

  networks_advanced {
    name = docker_network.sre_network.name
  }
}

# ------------------------
# Node Exporter
# ------------------------
resource "docker_image" "node_exporter" {
  name = "prom/node-exporter:latest"
}

resource "docker_container" "node_exporter" {
  name  = "node-exporter"
  image = docker_image.node_exporter.name

  ports {
    internal = 9100
    external = 9100
  }

  networks_advanced {
    name = docker_network.sre_network.name
  }
}
