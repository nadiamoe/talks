---
title: "Kubernetes outside of the cloud: Lessons learned after 3 years"
abstract: |-
  Kubernetes is most commonly run on cloud, and even more commonly on its managed form. However, self-managing k8s on
  metal is much more fun! In this talk I will walk you through some of the challenges I've found while doing this for
  the last three years, and share what are the tools I've used to conquer them. This talk will not cover the most basic
  kubernetes concepts, so it is intended for an audience that is either fearless, or already familiar with Kubernetes
  basics.
theme: default
class:
  - invert
paginate: true
footer: 'Nadia Santalla - <img src="https://fosdem.org/2025/favicon.ico"> FOSDEM 2025 - https://nadia.moe'
style: |
  /* Font Awesome 4 */
  @import 'https://maxcdn.bootstrapcdn.com/font-awesome/4.7.0/css/font-awesome.min.css';

  /* Align slide contents to top, not to center */
  section:not(.title) {
    align-content: start; /* Modern marpit */
    justify-content: flex-start; /* Old marpit */
    font-size: 1.5em;
  }

  /* Multi column slides */
  div.columns-2 {
    display: grid;
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 1rem;
  }

  /* Title slide does go centered */
  section.title {
    justify-content: center;
    text-align: center;
    font-size: 2.5em;
  }

  /* Logos in headers */
  h1 > img:not(.emoji),
  h2 > img:not(.emoji),
  footer img
  {
    height: 1em;
    vertical-align: -0.1em;
  }

---

<!-- _paginate: false -->
<!-- _class: title invert -->

# Cloudless k8s: Lessons after 3 years

---

## <i class="fa fa-address-book" aria-hidden="true"></i> Who am I

<div class="columns-2">
  <div>

  - Nadia Santalla Fdez. (she/her 🏳️‍⚧️)
    - 🌐 https://nadia.moe
    - ✉ `mailto:nadia@nadia.moe`
  - Senior software engineer @ Grafana
  - I read books and collect machine tools
  - ❤️ All things infrastructure
      - K8s

  </div>
  <div style="text-align: center;">

  ![Avatar h:10em](nadia.gif)

  </div>
</div>

---

## <i class="fa fa-calendar" aria-hidden="true"></i> Agenda

1. Intro to self-managed k8s
1. `kubeadm`
1. `kine`
1. `cilium`
1. `MetalLB`
1. `txqueuelen/stateless-dns`
1. Others

---

<!-- _paginate: false -->
<!-- _class: title invert -->

# Intro to self-managed k8s

---

## Out of the cloud? That's when

- You manage your own hardware
- You manage your own control plane
- You do not rely on external services (DNS)

---

## What is a Kubernete? <span style="opacity: 50%">(I mean, node)</span>

<div class="columns-2">
  <div>

  - A properly configured, running `kubelet` process
    - Connects to the k8s API and looks for `Pods` with a specific `nodeName`
  - The `kubelet` binary:
    - Lives on a host (linux) filesystem
    - Has configuration flags and files
    - Depends on other binaries
    - Should be ran at boot

  </div>
  <div style="text-align: center;">

![K8s is just linux h:20em](./scooby-doo-mask-k8s-tux.jpg)

  </div>
</div>

---

## What is a control plane?

<div class="columns-2">
  <div>

  - A series of services that make Kubernetes work
    - API
    - Database
    - Bunch of clients using the API
  - These services often run on Kubernetes itself
  - Often run machines dedicated to them (QoS)
  - A control plane node is just a node where (only) the control plane runs
    - Plus some conventional taints and labels

  </div>
  <div style="text-align: center;">

![CP nodes are just worker nodes h:20em](./scooby-doo-mask-cp-worker.jpg)

  </div>
</div>

---

## How does a control plane look in-cluster?

<div class="columns-2">
  <div>

  - A bunch of pods in `kube-system`
    - DB, API server, and controllers
    - Persist data on disk (`hostPath`)
  - These pods are responsible for
    - Serving the k8s API
    - Turning `Deployments` into `Pods`
    - Setting `nodeName` in `Pod` objects
  - When this happens, the `kubelet` creates containers for them
  - 🤔 Who creates the pods that create the pods?

  </div>
  <div>

```console
$> kubectl get pods -n kube-system
NAME                                        STATUS
cilium-ddll4                                Running
cilium-envoy-vk2hl                          Running
cilium-operator-555cfb9b88-tbz6d            Running
coredns-7c65d6cfc9-lsvnh                    Running
etcd-ubuntu-4gb-nbg1-1                      Running
kube-apiserver-ubuntu-4gb-nbg1-1            Running
kube-controller-manager-ubuntu-4gb-nbg1-1   Running
kube-scheduler-ubuntu-4gb-nbg1-1            Running
```

  </div>
</div>

---


## Static manifests!

<div class="columns-2">
  <div>

  - Static manifests are just files on disk
  - The `kubelet` blindly spins these pods up
    - (i.e. it creates containers for them)
  - In parallel, it tries to connect to the apiserver
    - When connected, registers these pods there (mirror pods)
  - Restrictions apply, but it's enough

  </div>
  <div>

```yaml
# cat /etc/kubernetes/manifests/kube-apiserver.yaml
apiVersion: v1
kind: Pod
metadata:
  labels:
    component: kube-apiserver
    tier: control-plane
  name: kube-apiserver
  namespace: kube-system
spec:
  containers:
  - command:
    - kube-apiserver
    - --advertise-address=10.0.0.30
    # ...
  volumes:
  - hostPath:
      path: /etc/kubernetes/pki
  # ...
```

  </div>
</div>

---

## So what's Kubernetes, really?

<div class="columns-2">
  <div>

  - A daemon running on a linux box
    - Any distro will work
    - (As long as you are okay taking care of it)
  - Fleet management tools like Ansible help

  </div>
  <div>

  - You'll encounter linux problems. Use a linux distro you're comfortable with.
  - Make sure your K8s distribution is not too opinionated or inflexible.

  </div>
</div>

<div style="
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 1rem;
  margin-top: 6em;
">
  <div style="text-align: center;">

![Fedora logo h:5em](https://upload.wikimedia.org/wikipedia/commons/thumb/3/3f/Fedora_logo.svg/267px-Fedora_logo.svg.png)

  </div>
  <div style="text-align: center;">

![Kubeadm logo h:5em](https://archlinux.org/static/logos/archlinux-logo-light-90dpi.d36c53534a2b.png)

  </div>
  <div style="text-align: center;">

![Debian logo h:5em](https://www.debian.org/logos/openlogo.svg)

  </div>
</div>

---

<!-- _paginate: false -->
<!-- _class: title invert -->

# <strike>Lessons learned</strike>

# Things I do

---

## ![Kubeadm logo](https://kubernetes.io/images/kubeadm-stacked-color.png) Kubeadm

<div class="columns-2">
  <div>

  - Kicking the tires on that binary is not trivial
    - Generating static manifests
    - Generating consistent configuration files
    - Adding conventional labels and taints
    - Creating RBAC objects
    - Creating TLS certificates
    - Deploy addons (kube-proxy, coredns)
    - Renovating certificates
  - Kubeadm can do all this!

  </div>
  <div>

```yaml
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
# Use a resolv.conf file without the curry domain/search to prevent ndots spam.
resolvConf: /etc/resolv-k8s.conf
# Wait this duration for pods to gracefully terminate.
shutdownGracePeriod: 40s
# Of the duration above, reserve this for critical pods.
shutdownGracePeriodCriticalPods: 20s
---
apiVersion: kubeadm.k8s.io/v1beta3
kind: ClusterConfiguration
clusterName: Curry
controlPlaneEndpoint: '{{ apiserver_host }}:6443'
networking:
  dnsDomain: cluster.local
  podSubnet: 10.185.0.0/16
  serviceSubnet: 10.96.0.0/12
etcd:
  external:
    endpoints:
      - 'https://{{ etcd_host }}:2379'
    certFile: /etc/kubernetes/pki/apiserver-etcd-client.crt
    keyFile: /etc/kubernetes/pki/apiserver-etcd-client.key
    caFile: /etc/kubernetes/pki/etcd/ca.crt
---
apiVersion: kubeadm.k8s.io/v1beta3
kind: InitConfiguration
nodeRegistration:
  ignorePreflightErrors:
    - ExternalEtcdVersion
skipPhases:
  # Cilium replaces kube-proxy.
  - addon/kube-proxy
```

  </div>
</div>

---

<!-- ## Graceful shutdown -->
<!---->
<!-- > https://kubernetes.io/docs/concepts/cluster-administration/node-shutdown/ -->
<!---->
<!-- <div class="columns-2"> -->
<!--   <div> -->
<!---->
<!--   - By default, on node shutdown the kubelet is killed and stops reporting -->
<!--   - CP takes some time to notice this and relocate pods -->
<!--   - Kubelet can be configured to stop pods before shutdown -->
<!--   - This can show as network hiccups -->
<!---->
<!--   </div> -->
<!--   <div> -->
<!---->
<!-- ```yaml -->
<!-- apiVersion: kubelet.config.k8s.io/v1beta1 -->
<!-- kind: KubeletConfiguration -->
<!-- # Wait this duration for pods to gracefully -->
<!-- # terminate. -->
<!-- shutdownGracePeriod: 40s -->
<!-- # Of the duration above, the following duration -->
<!-- # will be reserved for terminating critical -->
<!-- # pods after non-critical ones. -->
<!-- shutdownGracePeriodCriticalPods: 20s -->
<!-- ``` -->
<!--   </div> -->
<!-- </div> -->
<!---->
<!-- --- -->
<!---->
<!-- ## ![Kured logo](https://raw.githubusercontent.com/kubereboot/website/main/static/img/kured.png) Coordinated reboots with kured -->
<!---->
<!-- > https://github.com/kubereboot/kured -->
<!---->
<!-- <div class="columns-2"> -->
<!--   <div> -->
<!---->
<!--   - Updating linux often requires rebooting -->
<!--     - e.g. kernel upgrades -->
<!--   - This can be automated with ansible -->
<!--   - `kured` (Kubernetes reboot daemon) does this in a kubernetes way -->
<!--     - [Leases](https://kubernetes.io/docs/concepts/architecture/leases/) -->
<!--     - Cordon - drain - reboot -->
<!--     - Notifications -->
<!---->
<!--   </div> -->
<!--   <div> -->
<!---->
<!-- ```yaml -->
<!-- configuration: -->
<!--   period: 5m # reboot check period (default 1h0m0s) -->
<!--   useRebootSentinelHostPath: false -->
<!--   # Running kernel does not match any installed kernel. -->
<!--   rebootSentinelCommand: |- -->
<!--     bash -c '! grep -e $(uname -r) /usr/src/linux*/version > /dev/null' -->
<!--   # timeout after which the drain is aborted (default: 0, infinite time) -->
<!--   drainTimeout: 10m -->
<!--   # hold lock after reboot by this amount of time (default 0, disabled) -->
<!--   lockReleaseDelay: 2m -->
<!--   blockingPodSelector: -->
<!--     - tier=control-plane # Do not autoreboot control plane nodes. -->
<!-- ``` -->
<!---->
<!--   </div> -->
<!-- </div> -->
<!---->
<!---->
<!-- --- -->

## 🐂 Kine instead of etcd

<div class="columns-2">
  <div>

  > https://github.com/k3s-io/kine

  - etcd is great software built with certain tradeoffs in mind
    - SSD life does not seem to be one of them
  - etcd chewed 10% of my SSD lifespan in a year
  - Postgres chews nearly nothing
    - *This is anecdotical evidence
  - Kine allows using SQL DBs in palce of etcd
  - Kine can be deployed easily with kubeadm

  </div>
  <div>

```yaml
# cat /etc/kubernetes/kubeadm.yaml
# ...
etcd:
  external:
    endpoints:
      - https://10.0.0.9:2379
    certFile: /etc/kubernetes/pki/apiserver-etcd-client.crt
    keyFile: /etc/kubernetes/pki/apiserver-etcd-client.key
    caFile: /etc/kubernetes/pki/etcd/ca.crt
```


```yaml
# cat /etc/kubernetes/manifests/kine.yaml
apiVersion: v1
kind: Pod
spec:
  hostNetwork: true
  containers:
    - name: kine-postgres
      image: docker.io/postgres:15.8-alpine
      # ...
    - name: kine-kine
      image: docker.io/rancher/kine:v0.11.12-amd64
      # ...
```

  </div>
</div>

---

## <img style="vertical-align: -0.25em" src="https://raw.githubusercontent.com/cilium/cilium/main/Documentation/images/logo-dark.svg" alt="Cilium" /> as the CNI plugin

- Easily configurable through Helm chart
- Extremely well documented
- Works without `kube-proxy` (Kubeadm does too!)
- Less hard to debug
- Lots of knobs to tweak for metal
  - Interface names, encapsulation, custom routes, etc.
- You may want to delete nodeports
  - https://github.com/txqueuelen/cilium-nodeport-deleter

---

## <img style="vertical-align: -0.25em" src="https://raw.githubusercontent.com/cilium/cilium/main/Documentation/images/logo-dark.svg" alt="Cilium" /> egress gateway

<div class="columns-2">
  <div>

  - Egress gateways allow to control which IP address is used for outgoing traffic
  - Useful for multitenancy
    - Map tenants to IPs instead of nodes
    - Isolating IP reputation problems
  - Designated egress nodes

  </div>
  <div>

```yaml
apiVersion: cilium.io/v2
kind: CiliumEgressGatewayPolicy
metadata:
  name: nadia
spec:
  selectors:
    - namespaceSelector:
        matchLabels:
          owner: nadia
  destinationCIDRs: [ "0.0.0.0/0" ]
  egressGateway:
    egressIP: 88.99.146.130 # Nadia's IP.
    nodeSelector: {}  # Required even if it's empty.
```

  </div>
</div>

---

## You'll probably need a load balancer

<div class="columns-2">
  <div>

  - Pod and service IPs are not world-reachable
  - Your nodes may have public IPs (or a gateway)
  - Traffic from the internet cannot easily reach your pods, svcs, and ingress controller

<br />

```yaml
networking:
  dnsDomain: cluster.local
  podSubnet: 10.185.0.0/16
  serviceSubnet: 10.96.0.0/12
```

  </div>
  <div>

  - SVC depends on a single IP being reachable
  - `NodePort`
    - Scheduling constraints
  - `ExternalIP`
    - Which node's? SPOF
  - ... Or a load balancer

  </div>
</div>

---

## ![Metallb logo](https://raw.githubusercontent.com/metallb/metallb/main/website/static/images/logo/metallb-blue.svg) MetalLB as a load balancer

> https://metallb.io/

<div class="columns-2">
  <div>

  - Allows defining you any number of virtual IPs
  - Nodes take turns to announce VIPs
    - No need to bind them to nodes
  - CNI routes input traffic through the cluster
  - Implements failover using Gossip
    - https://en.wikipedia.org/wiki/Gossip_protocol
  - Also supports BGP

  </div>
  <div>

```yaml
---
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: outofcloud
  namespace: metallb
spec:
  addresses:
    - 116.203.0.9/32
---
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: outofcloud
  namespace: metallb
spec:
  ipAddressPools:
    - outofcloud
```

  </div>
</div>

> ⚠ Watch out for [`node.kubernetes.io/exclude-from-external-load-balancers`](https://kubernetes.io/docs/reference/labels-annotations-taints/#node-kubernetes-io-exclude-from-external-load-balancers)

---

<!-- _class: title invert -->

# ![Metallb logo](https://raw.githubusercontent.com/metallb/metallb/main/website/static/images/logo/metallb-blue.svg) MetalLB demo

---

## LoadBalancers and `externalTrafficPolicy`

> https://kubernetes.io/docs/tasks/access-application-cluster/create-external-load-balancer/#preserving-the-client-source-ip

 <div class="columns-2">
  <div>

  - LoadBalancers are great for exposing services
  - But are ultimately designed for balancing load
  - By default, traffic is spread across all nodes
    - `externalTrafficPolicy: Cluster`
  - MetalLB will announce from any node
  - Routing to other nodes requires natting
  - Some peculiar services will not like this

  </div>
  <div>

```yaml
apiVersion: v1
kind: Service
metadata:
  name: transmission-torrent
  annotations:
    metallb.universe.tf/address-pool: curry-torrent
spec:
  type: LoadBalancer
  # ⬇ Avoid obscuring source IP.
  externalTrafficPolicy: Local
  selector:
    app.kubernetes.io/name: transmission
  ports:
    - protocol: TCP
      name: torrent-tcp
      port: 31415
    - protocol: UDP
      name: torrent-udp
      port: 31415
```

  </div>
</div>

---

## ![External DNS logo](https://github.com/kubernetes-sigs/external-dns/raw/master/docs/img/external-dns.png) Kubernetes-aware DNS for external names

<div class="columns-2">
  <div>

  - As the number of applications you host grows, so does the number of domains
    - Wildcard records may fail short
  - External-dns creates A and AAAA records for
    - Ingresses
    - `LoadBalancer` services
    - Custom resources
  - ... but external DNS is not a DNS server

  </div>
  <div>
  <div style="text-align: center;">

  ![External DNS logo h:12em](https://github.com/kubernetes-sigs/external-dns/raw/master/docs/img/external-dns.png)

  </div>
  </div>
</div>

---

## DNS with `txqueuelen/stateless-dns`

`stateless-dns` is a Helm chart that combines `external-dns` and a stateless setup of PowerDNS

> https://github.com/txqueuelen/stateless-dns ([@kilokang](https://github.com/kilokang))

<div class="columns-2">
  <div>

  - Makes PowerDNS stateless
    - Create DNS zones at boot
    - Configure nits & grits of serial updates
    - Configures pdns API
  - Preconfigures external-dns to point to PDNS
  - Zones as code (`values.yaml`)
  - Highly available*

  </div>
  <div>

```yaml
# values.yaml
service:
  dnsUdp:
    enabled: true
    type: LoadBalancer
    annotations:
      metallb.universe.tf/address-pool: outofcloud
      metallb.universe.tf/allow-shared-ip: share
      external-dns.alpha.kubernetes.io/hostname: |-
        ns1.outofcloud.online,ns2.outofcloud.online
      external-dns.alpha.kubernetes.io/ttl: "60"
pdns:
  apiKeySecret:
    create: true
    valuePlain: '[DATA EXPUNGED]'
zones:
  outofcloud.online: |
    $ORIGIN .
    outofcloud.online 900 IN SOA ns1.outofcloud.online \
      nadia.nadia.moe 1 120 60 172800 60
    outofcloud.online 900 IN NS  ns1.outofcloud.online
    outofcloud.online 900 IN NS  ns2.outofcloud.online
```

  </div>
</div>

---

<!-- _class: title invert -->

# `stateless-dns` demo

---

<!-- ## Gitops, ![Flux logo](https://avatars.githubusercontent.com/u/52158677) FluxCD & ![Renovate logo](https://github.com/renovatebot/renovate/blob/main/docs/usage/assets/images/logo.png?raw=true) Renovate -->
<!---->
<!---->
<!---->
<!-- <div class="columns-2"> -->
<!--   <div> -->
<!---->
<!--   > https://fluxcd.io/ -->
<!--   > https://docs.renovatebot.com/ -->
<!---->
<!--   - Gitops is what makes Kubernetes worth it -->
<!--     - Always up-to-date inventory -->
<!--     - Central place for all your configs -->
<!--     - Building tooling on top of text is easy -->
<!--   - Renovate is awesome and can update -->
<!--     - Container images in manifests -->
<!--     - Container images in `values.yaml` -->
<!--     - Helm chart dependencies -->
<!--     - Anything you want -->
<!---->
<!--   </div> -->
<!--   <div> -->
<!---->
<!--   ![h:20em Gitea screenshot](./gitlog.png) -->
<!---->
<!--   </div> -->
<!-- </div> -->
<!---->
<!-- --- -->
<!---->
<!-- ## What about storage? -->
<!---->
<!-- State is hard, Kubernetes does not make it easier. Here are some things I've tried: -->
<!---->
<!-- <div class="columns-2"> -->
<!--   <div> -->
<!---->
<!--   - `nodeSelector` and `hostPath` -->
<!--     - Works okay. -->
<!--     - Your workloads cannot migrate. But that's hard anyway. -->
<!--     - Miss tooling/support around PVs/PVCs -->
<!--   - https://github.com/openebs/zfs-localpv -->
<!--     - Idiomatic PVC/PV objects -->
<!--     - Automatically creates ZFS datasets -->
<!--     - PVs and datasets have opaque UUIDs -->
<!---->
<!--   </div> -->
<!--   <div> -->
<!---->
<!-- ```yaml -->
<!-- apiVersion: v1 -->
<!-- kind: Pod -->
<!-- # .. -->
<!-- spec: -->
<!--   nodeSelector: -->
<!--     hostpath.storage.curry/z2: "true" -->
<!--   containers: -->
<!--   - name: app -->
<!--     volumeMounts: -->
<!--     - mountPath: /config -->
<!--       name: data -->
<!--   volumes: -->
<!--   - hostPath: -->
<!--       path: /mnt/znvme/k8s/app -->
<!--       type: Directory -->
<!--     name: data -->
<!-- ``` -->
<!---->
<!--   </div> -->
<!-- </div> -->
<!---->
<!-- --- -->
<!---->
<!-- ## What about storage? -->
<!---->
<!-- State is hard, Kubernetes does not make it easier. Here are some things I've tried: -->
<!---->
<!-- <div class="columns-2"> -->
<!--   <div> -->
<!---->
<!--   - `hostPath` PV and PVCs -->
<!--     - Doesn't need extra controllers -->
<!--     - Integrates with PVC/PV tooling -->
<!--   - Other stuff I haven't tried (yet) -->
<!--     - Ceph -->
<!--     - https://longhorn.io/ -->
<!--     - https://github.com/democratic-csi/democratic-csi -->
<!--     - https://github.com/kubevirt/hostpath-provisioner -->
<!---->
<!--   </div> -->
<!--   <div style="font-size: 0.6em;"> -->
<!---->
<!-- ```yaml -->
<!-- --- -->
<!-- apiVersion: v1 -->
<!-- kind: PersistentVolumeClaim -->
<!-- metadata: -->
<!--   name: "immich-library" -->
<!-- spec: -->
<!--   storageClassName: "" -->
<!--   volumeName: "immich-library" -->
<!-- --- -->
<!-- apiVersion: v1 -->
<!-- kind: PersistentVolume -->
<!-- metadata: -->
<!--   name: "immich-library" -->
<!-- spec: -->
<!--   storageClassName: "" -->
<!--   claimRef: -->
<!--     name: "immich-library" -->
<!--     namespace: "immich" -->
<!--   hostPath: -->
<!--     type: Directory -->
<!--     path: "/mnt/z2/k8s/immich-library" -->
<!--   nodeAffinity: -->
<!--     required: -->
<!--       nodeSelectorTerms: -->
<!--         - matchExpressions: -->
<!--             - key: hostpath.storage.curry/z2 -->
<!--               operator: In -->
<!--               values: ["true"] -->
<!-- ``` -->
<!--   </div> -->
<!-- </div> -->
<!---->
<!-- --- -->
<!---->
<!-- ## Databases -->
<!---->
<!-- <div class="columns-2"> -->
<!--   <div> -->
<!---->
<!--   - Really not very different from other applications, for most use cases -->
<!--   - Can be deployed with just a `StatefulSet` -->
<!--   - [`postgresql`](https://github.com/bitnami/charts/tree/main/bitnami/postgresql) and [`postgresql-ha`](https://github.com/bitnami/charts/tree/main/bitnami/postgresql-ha) Helm charts -->
<!--     - Easy to deploy and ship as dependencies -->
<!--     - HA with `repmgr` -->
<!--   - [Cloudnative-PG](https://cloudnative-pg.io/) creates postgres databases from YAML -->
<!--     - Just like a Deployment creates Pods -->
<!--     - Failover, switchover, rolling upgrades -->
<!--     - Works idiomatically with PVCs -->
<!---->
<!--   </div> -->
<!--   <div> -->
<!---->
<!-- ```yaml -->
<!-- apiVersion: postgresql.cnpg.io/v1 -->
<!-- kind: Cluster -->
<!-- metadata: -->
<!--   name: myapp-postgres -->
<!-- spec: -->
<!--   imageName: ghcr.io/cloudnative-pg/postgresql:17.2 -->
<!--   instances: 1 -->
<!--   postgresql: -->
<!--     parameters: -->
<!--       effective_io_concurrency: "32" -->
<!--       max_connections: "200" -->
<!--       shared_buffers: 1GB -->
<!---->
<!--   bootstrap: -->
<!--     initdb: -->
<!--       database: myapp -->
<!--       owner: myapp -->
<!--       secret: -->
<!--         name: myapp-postgres-user -->
<!---->
<!--   storage: -->
<!--     size: 10Gi -->
<!--     storageClass: myClass -->
<!--   resources: -->
<!--     limits: -->
<!--       cpu: "4" -->
<!--       memory: 4Gi -->
<!--     requests: -->
<!--       cpu: 200m -->
<!--       memory: 3Gi -->
<!-- ``` -->
<!---->
<!-- </div> -->
<!---->
<!-- --- -->

# Misc tools & approaches

<div class="columns-2">
  <div>

  - Gitops, gitops, gitops
    - Outsource your brain to git
    - ArgoCD & FluxCD are awesome
    - Renovatebot ❤️ Gitops
    - Forgejo works fantastically
  - Secrets management
    - 💔 Sops, SealedSecrets
    - Separate repository with YAMLs

  </div>
  <div>

  - Databases
    - CNPG [https://cloudnative-pg.io/](https://cloudnative-pg.io/)
    - Provisioning, user management, failover
  - Manifests over Helm
    - All manifests have the same schema
    - Every `values.yaml` is different
    - Do not depend on upstream for tweaks
  - Storage
    - Statically generated `hostpath` PV(C)s

  </div>
</div>

---

# Things I'd love to try

  - OS
    - Something with A/B updates
    - Talos, Flatcar
  - Storage
    - MinIO & AWS Mountpoint (PVs on S3)
  - Architecture
    - Multi-region, wireguard-based networking
    - Egress on (disposable) cloud

---

<!-- _class: title invert -->

# Q&A

---

<!-- _class: title invert -->

# Thank you! ❤️
