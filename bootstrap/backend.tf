terraform {
  backend "gcs" {
    bucket = "flyer-base-tofu-state"
    prefix = "bootstrap"
  }
}
