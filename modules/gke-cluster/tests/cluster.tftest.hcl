# Runs offline: tofu -chdir=modules/gke-cluster test
mock_provider "google" {
  mock_resource "google_container_cluster" {
    defaults = {
      master_auth = {
        cluster_ca_certificate = "LS0tLS1CRUdJTiBDRVJUSUZJQ0FURS0tLS0t"
      }
    }
  }
  mock_resource "google_service_account" {
    defaults = {
      email  = "flyerbase-nodes@demo.iam.gserviceaccount.com"
      member = "serviceAccount:flyerbase-nodes@demo.iam.gserviceaccount.com"
    }
  }
  mock_data "google_client_config" {
    defaults = {
      access_token = "token"
    }
  }
}

variables {
  project_id = "demo"
  region     = "us-central1"
  location   = "us-central1-a"
}

run "zonal_spot_dev" {
  command = plan

  assert {
    condition     = google_container_node_pool.default.node_config[0].spot && google_container_node_pool.default.autoscaling[0].min_node_count == 3
    error_message = "dev defaults: Spot, three nodes minimum"
  }

  assert {
    condition     = google_container_cluster.this.private_cluster_config[0].enable_private_nodes
    error_message = "nodes are private"
  }

  assert {
    condition     = google_container_cluster.this.workload_identity_config[0].workload_pool == "demo.svc.id.goog"
    error_message = "Workload Identity is on"
  }

  assert {
    condition     = output.client_auth.token == "token" && output.client_auth.client_certificate == null
    error_message = "shared output contract: token auth, no client certificate"
  }
}

run "regional_on_demand" {
  command = plan

  variables {
    location = "us-central1"
    spot     = false
  }

  assert {
    condition     = !google_container_node_pool.default.node_config[0].spot && google_container_cluster.this.location == "us-central1"
    error_message = "regional on-demand variant"
  }
}

run "no_sandbox_pool_by_default" {
  command = plan

  assert {
    condition     = length(google_container_node_pool.sandbox) == 0
    error_message = "no GKE Sandbox pool unless asked for"
  }
}

run "sandbox_pool" {
  command = plan

  variables {
    sandbox_pool = { min_node_count = 0 }
  }

  assert {
    condition     = google_container_node_pool.sandbox[0].node_config[0].sandbox_config[0].type == "GVISOR"
    error_message = "sandbox pool runs gVisor"
  }

  assert {
    condition     = google_container_node_pool.sandbox[0].autoscaling[0].min_node_count == 0 && google_container_node_pool.sandbox[0].node_config[0].machine_type == "e2-standard-2"
    error_message = "sandbox pool takes its size and defaults"
  }

  assert {
    condition     = google_container_node_pool.sandbox[0].node_config[0].disk_size_gb == var.disk_size_gb
    error_message = "sandbox nodes have the cluster's disk size unless told otherwise"
  }
}

run "sandbox_pool_with_its_own_disk" {
  command = plan

  variables {
    sandbox_pool = { disk_size_gb = 30 }
  }

  assert {
    condition     = google_container_node_pool.sandbox[0].node_config[0].disk_size_gb == 30 && google_container_node_pool.default.node_config[0].disk_size_gb == var.disk_size_gb
    error_message = "only the sandbox nodes get the other disk size"
  }
}

run "sandbox_pool_rejects_bad_sizes" {
  command = plan

  variables {
    sandbox_pool = { min_node_count = 2, max_node_count = 1 }
  }

  expect_failures = [var.sandbox_pool]
}

run "metrics_stay_off_by_default" {
  command = plan

  assert {
    condition     = !google_container_cluster.this.monitoring_config[0].managed_prometheus[0].enabled && google_container_cluster.this.monitoring_config[0].enable_components == toset(["SYSTEM_COMPONENTS"])
    error_message = "managed Prometheus bills each sample, so it is asked for"
  }
}

run "state_metrics_need_managed_prometheus" {
  command = plan

  variables {
    monitoring_components = ["SYSTEM_COMPONENTS", "POD"]
  }

  expect_failures = [var.monitoring_components]
}
