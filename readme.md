Вся документация переехала вот [сюда ](docs)

```toml
version = 2

[plugins."io.containerd.grpc.v1.cri".registry]
  [plugins."io.containerd.grpc.v1.cri".registry.mirrors]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."docker.io"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."ghcr.io"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."gcr.io"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."k8s.gcr.io"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."quay.io"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."public.ecr.aws"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."mcr.microsoft.com"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."nvcr.io"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."docker.elastic.co"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."registry.redhat.io"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."icr.io"]
      endpoint = ["https://zot.okbtsp.corp"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."registry.gitlab.com"]
      endpoint = ["https://zot.okbtsp.corp"]
```

```yaml
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: coredns-custom
  namespace: kube-system
data:
  local.server: |
    rancher.okbtsp.local:53 {
        hosts {
            10.10.61.49 rancher.okbtsp.local
            fallthrough
        }
    }
---
```
