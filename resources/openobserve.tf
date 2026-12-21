resource "kubernetes_namespace_v1" "open_observe_system" {
  metadata {
    name = "open-observe-system"
  }
}

# Before applying, create these secrets in the production Azure Key Vault:
#   - tranzr-openobserve-root-email
#   - tranzr-openobserve-root-password
#   - tranzr-openobserve-report-server-secret  (long random string)
#   - openobserve-ingest-auth                  ("Basic <base64(email:o2oi_token)>")
resource "kubernetes_manifest" "openobserve_credentials_external_secret" {
  manifest = {
    apiVersion = "external-secrets.io/v1"
    kind       = "ExternalSecret"
    metadata = {
      name      = "openobserve-credentials"
      namespace = local.openobserve_namespace
    }
    spec = {
      refreshInterval = "1h"
      secretStoreRef = {
        name = "azure-kv-cluster-store"
        kind = "ClusterSecretStore"
      }
      target = {
        name           = local.openobserve_secret_name
        creationPolicy = "Owner"
      }
      data = [
        {
          secretKey = "ZO_ROOT_USER_EMAIL"
          remoteRef = {
            key = "tranzr-openobserve-root-email"
          }
        },
        {
          secretKey = "ZO_ROOT_USER_PASSWORD"
          remoteRef = {
            key = "tranzr-openobserve-root-password"
          }
        },
        {
          secretKey = "ZO_REPORT_SERVER_SECRET"
          remoteRef = {
            key = "tranzr-openobserve-report-server-secret"
          }
        },
        {
          secretKey = "OO_INGEST_AUTH"
          remoteRef = {
            key = "openobserve-ingest-auth"
          }
        },
      ]
    }
  }

  depends_on = [
    kubernetes_namespace_v1.open_observe_system,
    kubernetes_manifest.azure_kv_cluster_store,
  ]
}

resource "helm_release" "open_observe" {
  name       = local.openobserve_standalone_release
  repository = "https://charts.openobserve.ai"
  chart      = "openobserve-standalone"
  version    = "1.1.15"
  namespace  = local.openobserve_namespace
  timeout    = 600
  wait       = true

  values = [
    yamlencode({
      auth = {
        ZO_ROOT_USER_EMAIL    = ""
        ZO_ROOT_USER_PASSWORD = ""
        ZO_ROOT_USER_TOKEN    = ""
        existingRootUserSecret = {
          name        = local.openobserve_secret_name
          emailKey    = "ZO_ROOT_USER_EMAIL"
          passwordKey = "ZO_ROOT_USER_PASSWORD"
        }
      }
      reportServerSecret = {
        existingSecret = local.openobserve_secret_name
      }
      config = {
        ZO_LOCAL_MODE                  = "true"
        ZO_LOCAL_MODE_STORAGE          = "disk"
        ZO_TELEMETRY                   = "false"
        ZO_COMPACT_DATA_RETENTION_DAYS = "7"
        ZO_WEB_URL                     = "https://${local.openobserve_ui_hostname}"
      }
      extraEnv = [
        {
          name  = "ZO_CORS_ALLOWED_ORIGINS"
          value = local.openobserve_cors_origins
        },
      ]
      persistence = {
        enabled      = true
        size         = "50Gi"
        storageClass = local.openobserve_storage_class
        accessModes  = ["ReadWriteOnce"]
      }
      service = {
        type = "ClusterIP"
      }
      ingress = {
        enabled = false
      }
      gateway = {
        enabled = false
      }
      minio = {
        enabled = false
      }
      resources = {
        requests = {
          cpu    = "250m"
          memory = "1Gi"
        }
        limits = {
          cpu    = "2"
          memory = "4Gi"
        }
      }
    }),
  ]

  depends_on = [
    kubernetes_manifest.openobserve_credentials_external_secret,
  ]
}

# Official OpenObserve Collector (managed by opentelemetry-operator installed in crds/).
# Gateway OTLP Service:
#   openobserve-collector-gateway-collector.open-observe-system.svc.cluster.local:4317
resource "helm_release" "openobserve_collector" {
  name       = "openobserve-collector"
  repository = "https://charts.openobserve.ai"
  chart      = "openobserve-collector"
  version    = "0.11.0"
  namespace  = local.openobserve_namespace
  timeout    = 600
  wait       = true

  values = [
    yamlencode({
      k8sCluster = local.openobserve_cluster_label
      "kube-state-metrics" = {
        enabled = false
      }
      exporters = {
        "otlphttp/openobserve" = {
          endpoint = local.openobserve_standalone_url
          headers = {
            Authorization = "$${env:OO_AUTH}"
          }
        }
        "otlphttp/openobserve_k8s_events" = {
          endpoint = local.openobserve_standalone_url
          headers = {
            Authorization = "$${env:OO_AUTH}"
            "stream-name" = "k8s_events"
          }
        }
      }
      agent = {
        extraEnv = [
          {
            name = "OO_AUTH"
            valueFrom = {
              secretKeyRef = {
                name = local.openobserve_secret_name
                key  = "OO_INGEST_AUTH"
              }
            }
          },
        ]
        resources = {
          requests = {
            cpu    = "100m"
            memory = "256Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "1Gi"
          }
        }
        receivers = {
          "filelog/std" = {
            include = local.openobserve_filelog_include
            exclude = local.openobserve_filelog_exclude
          }
        }
        service = {
          pipelines = {
            metrics = null
          }
        }
      }
      gateway = {
        enabled  = true
        replicas = 1
        extraEnv = [
          {
            name = "OO_AUTH"
            valueFrom = {
              secretKeyRef = {
                name = local.openobserve_secret_name
                key  = "OO_INGEST_AUTH"
              }
            }
          },
        ]
        resources = {
          requests = {
            cpu    = "200m"
            memory = "512Mi"
          }
          limits = {
            cpu    = "1"
            memory = "2Gi"
          }
        }
        service = {
          pipelines = {
            "logs/k8s_events"     = null
            "metrics/k8s_cluster" = null
            logs = {
              receivers  = ["otlp"]
              processors = ["memory_limiter", "resourcedetection", "attributes", "k8sattributes", "batch"]
              exporters  = ["otlphttp/openobserve"]
            }
            metrics = {
              receivers  = ["otlp"]
              processors = ["memory_limiter", "resourcedetection", "attributes", "k8sattributes", "batch"]
              exporters  = ["otlphttp/openobserve"]
            }
          }
        }
      }
    }),
  ]

  depends_on = [
    helm_release.open_observe,
    kubernetes_manifest.openobserve_credentials_external_secret,
  ]
}
