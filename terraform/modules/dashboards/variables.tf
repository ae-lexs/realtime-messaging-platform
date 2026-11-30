# ─────────────────────────────────────────────
# REQUIRED VARIABLES (no defaults)
# ─────────────────────────────────────────────

variable "project_id" {
  description = "GCP project that holds the dashboard and the Managed Prometheus series."
  type        = string
}

variable "name_prefix" {
  description = "Prefix for the dashboard display name (e.g. messaging-dev)."
  type        = string
}

# ─────────────────────────────────────────────
# OPTIONAL VARIABLES
# ─────────────────────────────────────────────

variable "job" {
  description = "Prometheus `job` label of the service to chart (its Kubernetes Deployment name)."
  type        = string
  default     = "chatmgmt"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.job))
    error_message = "job must be a lowercase Kubernetes name: it is interpolated into PromQL."
  }
}

variable "namespace" {
  description = "Kubernetes namespace whose containers the saturation tiles chart."
  type        = string
  default     = "messaging"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.namespace))
    error_message = "namespace must be a lowercase Kubernetes name: it is interpolated into PromQL."
  }
}

variable "rate_window" {
  description = "PromQL range for rate() in every tile. At least 4x the 60 s export interval, so a rate always spans several samples."
  type        = string
  default     = "5m"

  validation {
    condition     = can(regex("^([4-9]|[1-9][0-9]+)m$|^[1-9][0-9]*h$", var.rate_window))
    error_message = "rate_window must be at least 4m (four 60 s export intervals), in whole minutes or hours, e.g. 5m."
  }
}
