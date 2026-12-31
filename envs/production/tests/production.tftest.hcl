# The example as a whole. Runs offline: tofu -chdir=envs/production test
mock_provider "google" {
  mock_resource "google_container_cluster" {
    defaults = {
      endpoint = "192.0.2.1"
      master_auth = {
        cluster_ca_certificate = "LS0tLS1CRUdJTiBDRVJUSUZJQ0FURS0tLS0t"
      }
    }
  }
  mock_resource "google_service_account" {
    defaults = {
      email  = "flyerbase-prod-nodes@acme-prod.iam.gserviceaccount.com"
      member = "serviceAccount:flyerbase-prod-nodes@acme-prod.iam.gserviceaccount.com"
    }
  }
  mock_data "google_project" {
    defaults = {
      number = "123456789"
    }
  }
  mock_data "google_client_config" {
    defaults = {
      access_token = "token"
    }
  }
}
mock_provider "helm" {}

variables {
  project_id     = "acme-prod"
  region         = "us-central1"
  zones          = ["us-central1-a", "us-central1-b", "us-central1-c"]
  backup_region  = "us-east1"
  files_location = "US"
  state_bucket   = "acme-prod-tofu-state"
  state_kms_key  = "projects/acme-prod/locations/us-central1/keyRings/tofu-state/cryptoKeys/tofu-state"
  master_authorized_networks = [
    { cidr_block = "203.0.113.0/24", display_name = "office" },
  ]
}

run "production" {
  command = plan

  assert {
    condition     = module.cluster.location == "us-central1"
    error_message = "the control plane is regional"
  }

  assert {
    condition     = module.cluster.settings.zones == toset(["us-central1-a", "us-central1-b", "us-central1-c"]) && !module.cluster.settings.spot && module.cluster.settings.min_nodes == 6
    error_message = "on-demand nodes, two in each of three zones"
  }

  assert {
    condition     = module.cluster.settings.deletion_protection
    error_message = "tofu destroy can't take the cluster"
  }

  assert {
    condition     = module.cluster.settings.managed_prometheus && contains(module.cluster.settings.logging, "WORKLOADS")
    error_message = "metrics are collected and what the pods log is kept"
  }

  assert {
    condition     = module.platform.bucket_settings["backups"].location == "US-EAST1" && module.platform.bucket_settings["events-archive"].location == "US-EAST1" && module.platform.bucket_settings["storage"].location == "US"
    error_message = "backups and the archive are in the second region, and files in more than one"
  }

  assert {
    condition     = alltrue([for b in module.platform.bucket_settings : b.versioning && !b.force_destroy])
    error_message = "every bucket keeps old versions, and none is destroyed with what is in it"
  }

  # 21 days until Barman deletes a backup, and the versions' days.
  assert {
    condition     = alltrue([for b in module.platform.bucket_settings : b.noncurrent_days + b.soft_delete_days <= 7])
    error_message = "an erased person has to be gone after 30 days"
  }

  assert {
    condition     = module.platform.bucket_settings["backups"].retention_days == 14 && !module.platform.bucket_settings["backups"].retention_locked
    error_message = "backups are kept, and the lock is a choice of its own"
  }

  assert {
    condition     = module.platform.bucket_settings["events-archive"].retention_days == null
    error_message = "a retention would keep an erasure out of the archive"
  }
}

run "locked" {
  command = plan

  variables {
    lock_backups = true
  }

  assert {
    condition     = module.platform.bucket_settings["backups"].retention_locked && !module.platform.bucket_settings["storage"].retention_locked
    error_message = "only the backups are locked"
  }
}

run "backups_in_the_same_region" {
  command = plan

  variables {
    backup_region = "us-central1"
  }

  expect_failures = [var.backup_region]
}

run "two_zones" {
  command = plan

  variables {
    zones = ["us-central1-a", "us-central1-b", "us-central1-b"]
  }

  expect_failures = [var.zones]
}

run "open_to_everybody" {
  command = plan

  variables {
    master_authorized_networks = [{ cidr_block = "0.0.0.0/0", display_name = "everybody" }]
  }

  expect_failures = [var.master_authorized_networks]
}

run "backups_past_the_erasure_window" {
  command = plan

  variables {
    backup_retention_days = 30
  }

  expect_failures = [var.backup_retention_days]
}
