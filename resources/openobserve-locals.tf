locals {
  openobserve_namespace     = kubernetes_namespace_v1.open_observe_system.metadata[0].name
  openobserve_storage_class = "hcloud-volumes"
  openobserve_cluster_label = "tranzrmoves"
  openobserve_secret_name   = "tranzr-openobserve-credentials"

  openobserve_standalone_release = "open-observe"
  openobserve_standalone_service = "open-observe-openobserve-standalone"
  openobserve_standalone_port    = 5080
  openobserve_standalone_url     = "http://${local.openobserve_standalone_service}.${local.openobserve_namespace}.svc.cluster.local:${local.openobserve_standalone_port}/api/default"

  openobserve_ui_hostname  = "observe.tranzzer.com"
  openobserve_rum_hostname = "rum.tranzzer.com"
  openobserve_cors_origins = "https://drivers.tranzzer.com"

  # Shared Gateway API gateway deployed by tranzr-gitops (wildcard *.tranzzer.com).
  openobserve_gateway = {
    name      = "tranzr-gateway"
    namespace = "tranzr-moves-system"
  }

  # Scope pod log tailing strictly to the Tranzzer application namespace.
  openobserve_filelog_include = [
    "/var/log/pods/tranzr-moves-system_*/*/*.log",
  ]

  openobserve_filelog_exclude = [
    "/var/log/pods/*/otel-collector/*.log",
    "/var/log/pods/*/otc-container/*.log",
    "/var/log/pods/*/openobserve-ingester/*.log",
  ]
}
