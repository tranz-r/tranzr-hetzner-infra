# OpenObserve Gateway API routes on Hetzner (attached to tranzr-gateway, wildcard *.tranzzer.com).
#   - observe.tranzzer.com → full UI/API (/)
#   - rum.tranzzer.com     → strictly path-scoped to /rum/v1/default (UI/admin returns 404)

resource "kubernetes_manifest" "openobserve_ui_https_route" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = "open-observe-ui-route"
      namespace = local.openobserve_namespace
    }
    spec = {
      parentRefs = [
        {
          name        = local.openobserve_gateway.name
          namespace   = local.openobserve_gateway.namespace
          sectionName = "https"
        },
      ]
      hostnames = [local.openobserve_ui_hostname]
      rules = [
        {
          matches = [
            {
              path = {
                type  = "PathPrefix"
                value = "/"
              }
            },
          ]
          backendRefs = [
            {
              name = local.openobserve_standalone_service
              port = local.openobserve_standalone_port
            },
          ]
        },
      ]
    }
  }

  depends_on = [
    helm_release.nginx_gateway_fabric,
    helm_release.open_observe,
  ]
}

resource "kubernetes_manifest" "openobserve_ui_http_redirect_route" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = "open-observe-ui-http-redirect"
      namespace = local.openobserve_namespace
    }
    spec = {
      parentRefs = [
        {
          name        = local.openobserve_gateway.name
          namespace   = local.openobserve_gateway.namespace
          sectionName = "http"
        },
      ]
      hostnames = [local.openobserve_ui_hostname]
      rules = [
        {
          filters = [
            {
              type = "RequestRedirect"
              requestRedirect = {
                scheme     = "https"
                statusCode = 308
              }
            },
          ]
        },
      ]
    }
  }

  depends_on = [
    helm_release.nginx_gateway_fabric,
  ]
}

resource "kubernetes_manifest" "openobserve_rum_https_route" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = "open-observe-rum-route"
      namespace = local.openobserve_namespace
    }
    spec = {
      parentRefs = [
        {
          name        = local.openobserve_gateway.name
          namespace   = local.openobserve_gateway.namespace
          sectionName = "https"
        },
      ]
      hostnames = [local.openobserve_rum_hostname]
      rules = [
        {
          matches = [
            {
              path = {
                type  = "PathPrefix"
                value = "/rum/v1/default"
              }
            },
          ]
          backendRefs = [
            {
              name = local.openobserve_standalone_service
              port = local.openobserve_standalone_port
            },
          ]
        },
      ]
    }
  }

  depends_on = [
    helm_release.nginx_gateway_fabric,
    helm_release.open_observe,
  ]
}

resource "kubernetes_manifest" "openobserve_rum_http_redirect_route" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = "open-observe-rum-http-redirect"
      namespace = local.openobserve_namespace
    }
    spec = {
      parentRefs = [
        {
          name        = local.openobserve_gateway.name
          namespace   = local.openobserve_gateway.namespace
          sectionName = "http"
        },
      ]
      hostnames = [local.openobserve_rum_hostname]
      rules = [
        {
          filters = [
            {
              type = "RequestRedirect"
              requestRedirect = {
                scheme     = "https"
                statusCode = 308
              }
            },
          ]
        },
      ]
    }
  }

  depends_on = [
    helm_release.nginx_gateway_fabric,
  ]
}
