# Management Cluster: K3s + Rancher + HAProxy Load Balancer

- [Management Cluster: K3s + Rancher + HAProxy Load Balancer](#management-cluster-k3s--rancher--haproxy-load-balancer)
  - [Обзор архитектуры](#обзор-архитектуры)
  - [Компоненты системы](#компоненты-системы)
    - [1. HAProxy Load Balancer для Talos-кластеров](#1-haproxy-load-balancer-для-talos-кластеров)
    - [2. Rancher Server](#2-rancher-server)
    - [3. Traefik Ingress Controller](#3-traefik-ingress-controller)
  - [Docker Compose конфигурация](#docker-compose-конфигурация)
  - [HAProxy динамическая конфигурация](#haproxy-динамическая-конфигурация)
    - [Шаблон конфигурации (`haproxy.cfg.j2`)](#шаблон-конфигурации-haproxycfgj2)
    - [Генерация конфигурации (`entrypoint.py`)](#генерация-конфигурации-entrypointpy)
  - [Production-рекомендации](#production-рекомендации)

## Обзор архитектуры

Этот проект предоставляет **единый management-стек** для управления Kubernetes-кластерами на базе Talos Linux через Rancher. Архитектура включает:

- **K3s в Docker** - легковесный Kubernetes для запуска Rancher (во production заменяется на отдельный Talos-кластер)
- **Rancher v2.12+** - централизованное управление fleet кластерами
- **HAProxy Load Balancer** - маршрутизация трафика к API-серверам управляемых кластеров по домену
- **CoreDNS-интеграция** - решение для корректной работы внутренних доменов в Rancher

```mermaid
graph LR
    Client -->|https| HAProxy
    HAProxy -->|SNI routing| Cluster1[Cluster1 API]
    HAProxy -->|SNI routing| Cluster2[Cluster2 API]
    Rancher -->|Management API| HAProxy
    Traefik -->|Ingress| RancherUI
```

## Компоненты системы

### 1. HAProxy Load Balancer для Talos-кластеров

**Назначение:**  
Обеспечивает маршрутизацию трафика к API-серверам управляемых кластеров на основе SNI (Server Name Indication), позволяя управлять несколькими кластерами через один endpoint.

**Особенности реализации:**

- Динамическая генерация конфигурации на основе YAML-описания кластеров
- Статистика в реальном времени на порту 8404 (`/stats`)
- Балансировка нагрузки между controlplane-нодами каждого кластера
- Автоматическое отклонение запросов с неизвестными доменами

**Конфигурация (`config.yaml`):**

```yaml
clusters:
  - name: talos-cluster-test
    dns: talos-cluster-test.okbtsp.corp
    master_ips:
      - 10.10.61.61
      - 10.10.61.62
      - 10.10.61.63
```

### 2. Rancher Server

**Назначение:**  
Единая панель управления для:

- Регистрации и управления кластерами Talos
- Развертывания приложений через Catalog
- Управления fleet кластерами
- Настройки RBAC и мульти-тенантности

**Критическая особенность DNS:**  
По умолчанию Rancher **не может разрешать внутренние домены** (например, `rancher.okbtsp.local`), что вызывает проблемы при работе с внутренними сервисами. Для исправления требуется настроить кастомную конфигурацию CoreDNS:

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

### 3. Traefik Ingress Controller

**Назначение:**  
Обеспечивает доступ к веб-интерфейсу Rancher и другим сервисам через стандартные HTTP/HTTPS порты.

## Docker Compose конфигурация

```yaml
services:
  talos-lb:
    build: ./talos-haproxy-lb
    ports:
      - "6443:6443" # Kubernetes API
      - "8404:8404" # HAProxy статистика
    volumes:
      - ./haproxy-data:/etc/haproxy
      - ./talos-haproxy-lb:/app
    restart: unless-stopped

  rancher:
    image: rancher/rancher:v2.12-head
    ports:
      - "8080:80"
      - "8443:443" # Rancher UI/API
    environment:
      - CATTLE_TLS_CA=/cert/ca.crt
      - CATTLE_TLS_KEY=/cert/key.key
      - CATTLE_TLS_CERT=/cert/cert.crt
    volumes:
      - ./rancher-data:/var/lib/rancher
      - ./rancher-certs:/etc/rancher/ssl/
    restart: unless-stopped

  traefik:
    image: gitlab.okbtsp.corp:443/oit/services/dependency_proxy/containers/traefik:v3.3.4
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - /etc/ssl/certs:/etc/ssl/certs:ro
      - ./traefik/etc-traefik:/etc/traefik/
    restart: unless-stopped

networks:
  rancher:
    ipam:
      config:
        - subnet: 10.254.251.0/24
          gateway: 10.254.251.1
```

## HAProxy динамическая конфигурация

### Шаблон конфигурации (`haproxy.cfg.j2`)

```jinja
frontend k8s_api
    bind *:6443
    mode tcp
    tcp-request inspect-delay 5s
    tcp-request content accept if { req.ssl_hello_type 1 }
{% for cluster in clusters %}
    use_backend k8s_{{ cluster.name }} if { req.ssl_sni -i {{ cluster.dns }} }
{% endfor %}
    default_backend k8s_reject

{% for cluster in clusters %}
backend k8s_{{ cluster.name }}
    mode tcp
    balance roundrobin
{%   for ip in cluster.master_ips %}
    server {{ cluster.name }}-{{ loop.index }} {{ ip }}:6443 check
{%   endfor %}
{% endfor %}
```

### Генерация конфигурации (`entrypoint.py`)

Python-скрипт динамически генерирует конфигурацию HAProxy из шаблона и YAML-конфига перед запуском сервиса.

## Production-рекомендации

1. **Смена runtime:**  
   Замените K3s в Docker на полноценный Talos-кластер для management-плоскости.

2. **Высокая доступность:**

   - Запустите Rancher в режиме HA с 3+ нодами
   - Используйте внешний PostgreSQL кластер вместо встроенного

3. **Безопасность:**

   - Отключите `privileged: true` для Rancher после первоначальной настройки
   - Настройте TLS-termination на уровне ingress-контроллера
   - Используйте отдельные сертификаты для каждого управляемого кластера

4. **DNS-инфраструктура:**

   - Замените статический CoreDNS ConfigMap на интеграцию с корпоративным DNS
   - Настройте автоматическое обновление записей при добавлении/удалении кластеров

5. **Мониторинг:**
   - Интегрируйте HAProxy статистику с Prometheus
   - Настройте алерты для Rancher API и HAProxy
   - Добавьте tracing для Rancher API через OpenTelemetry

> **Важно:** Для production-сред всегда используйте отдельный management-кластер Talos, а не K3s в Docker. Docker-версия предназначена только для разработки и тестирования.
