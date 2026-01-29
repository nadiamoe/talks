---
title: "An introductory journey through Kubernetes networking"
abstract: |-
  At this point you probably know what a Kubernete is, but why and how do Kubernetes network?
  In this talk I will try to cover why Kubernetes needs a networking layer, what are Pod and Service IPs, how and where
  load balancing happens, how kube-dns works its magic, and how Kubernetes nodes communicate, among other things.
  Audience is expected to have basic, beginner-level knowledge about Kubernetes and IP networking, probably about as 
  much as you would get if you have ever run `kubectl` and configured your home router.
theme: default
class:
  - invert
paginate: true
footer: 'Nadia Santalla - Barcelona Free Software - https://nadia.moe'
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
  div.columns-2 > div:has(> p > img) {
    text-align: center;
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
  footer img {
    height: 1em;
    vertical-align: -0.1em;
  }

---

<!-- _paginate: false -->
<!-- _class: title invert -->

# An introductory journey through Kubernetes networking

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

1. Containers, pods and services
1. Container Network Interface
1. Pods
1. Services
1. Cluster DNS
1. Ingresses

---

## Containers, pods and services

<div class="columns-2">
  <div>

  - Container:
    - 🚫 Doesn't have an IP, belongs to a node
    - Self-contained application image
    - Running on dedicated namespaces
  - Pod:
    - 🌐 Has an IP, belongs to a node
    - Group of containers, usually one
    - Smallest compute unit
  - Service:
    - 🌐 Has an IP, spans across nodes
    - Load-balanced group of pods
    - Typically, an application

  </div>
  <div>

  ![Cluster network diagram](https://kubernetes.io/docs/images/kubernetes-cluster-network.svg)

  </div>
</div>

---

## Can't hold all these IPs!

> 💬 But my machine already has an IP! I run 100 services on it and it works fine!

- Any number of pods of any application may be scheduled on any node
  - Without fighting for ports
  - Without having to know how to configure the application
- It makes load balancing easier: Worry only about destination IP

<br>

> 💬 Okay, but why have VIPs for services? DNS does that!

- Many implementations do not respect record TTLs
- Some applications only perform lookups on startup
- If respected, low TTL would put a heavy load on the DNS server

---

## Container Network Interface

- Kubernetes does not concern itself with how containers are run
- And neither about how they get a network
- CNI plugins:
  - Create network interfaces for the pods
  - Allocate IPs for them (most of the time)
  - Make the network work (pod-to-pod, service-to-pod, pod-to-world, etc)
  - ... sometimes, they do other things too

<div class="columns-2">
  <div style="text-align: center">

![Cilium logo h:4em](https://raw.githubusercontent.com/cilium/cilium/main/Documentation/images/logo-dark.svg)

  </div>
  <div style="text-align: center">

![Calico logo h:4em](https://www.tigera.io/app/uploads/2021/07/calico_logo_white.svg)

  </div>
</div>

---

<!-- _class: title invert -->

## Pods

---

## Pods

<div class="columns-2">
  <div>

  - Run on a dedicated _network namespace_
    - Have their own IP address,
    - interfaces,
    - and routes
  - Multiple containers share the same `localhost`
  - CNI plugins make stuff available

```yaml
apiVersion: v1
kind: Pod
status:
  podIP: 10.185.4.19
  podIPs:
  - ip: 10.185.4.19
```

  </div>
  <div>

```console
some-pod$ ip addr
1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 [...]
    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
    inet 127.0.0.1/8 scope host lo
       valid_lft forever preferred_lft forever
    inet6 ::1/128 scope host
       valid_lft forever preferred_lft forever
21: eth0@if22: <BROADCAST,MULTICAST,UP,LOWER_UP,M-DOWN> mtu 1500 [...]
    link/ether 7e:74:0c:e8:5b:a5 brd ff:ff:ff:ff:ff:ff
    inet 10.185.4.19/32 scope global eth0
       valid_lft forever preferred_lft forever
    inet6 fe80::7c74:cff:fee8:5ba5/64 scope link
       valid_lft forever preferred_lft forever

some-pod$ ip route
default via 10.185.4.67 dev eth0 # 🤔❔
10.185.4.67 dev eth0 scope link
```

```console
some-node# ip addr | grep ...
4: cilium_host@cilium_net: <BROADCAST,MULTICAST,NOARP,UP,LOWER_UP> mtu 1500 [...]
    link/ether d2:c1:63:06:ab:a4 brd ff:ff:ff:ff:ff:ff
    inet 10.185.4.67/32 scope global cilium_host
       valid_lft forever preferred_lft forever
    inet6 fe80::d0c1:63ff:fe06:aba4/64 scope link proto kernel_ll
       valid_lft forever preferred_lft forever
```

  </div>
</div>

---

## Pod-to-pod communication

  - How do pods talk to each other? CNI-dependent answer
  - Interfacing with kernel primitives
    - iptables, ipvs, ipset, iproute2, veth
  - Inside a node, the kernel keeps track of all this hops

<div style="text-align: center">

```mermaid
flowchart
    subgraph node1 [Node 10.0.0.31_]
    pod1[pod/my-app-x7kv6
    10.185.1.116
    ]

    pod2[pod/my-app-s8fj7
    10.185.1.47
    ]

    pod1 <--> Kernel <--> pod2

    end
```

 </div>

---

## Pod-to-pod communication across nodes

<div class="columns-2">
  <div>

```mermaid
---
title: Encapsulation (VXLAN)
---
flowchart 
    subgraph node1 [Node 10.0.0.31_]
    pod1[pod/my-app-x7kv6
    10.185.1.116
    ]
    end

    subgraph node2 [Node 10.0.1.45_]
    pod2[pod/my-app-s8fj7
    10.185.3.47
    ]
    end


    router(🔄 Router
    10.0.0.0/24_
    10.0.1.0/24_
    )

    node1 <--"
    To: 10.0.1.45
    (VXLAN to: 10.185.3.47)__
    "--> router
    node2 <--"
    To: 10.0.0.31
    (VXLAN to: 10.185.1.116)___
    "--> router
```

  </div>
  <div>

```mermaid
---
title: Direct routing
---
flowchart
    subgraph node1 [Node 10.0.0.31_]
    pod1[pod/my-app-x7kv6
    10.185.1.116
    ]
    end

    subgraph node2 [Node 10.0.0.32_]
    pod2[pod/my-app-s8fj7
    10.185.3.47
    ]
    end

    subgraph LAN
      direction LR
      node1
      node2
    end

    node1 <--> node2
```

```console
10.0.0.31# ip route
default via 10.0.0.1 dev enp0s31f6 proto static
10.0.0.0/24 dev enp0s31f6 proto kernel scope link src 10.0.0.31
10.185.3.0/24 via 10.0.0.32 dev enp0s31f6 proto kernel

10.0.0.32# ip route
default via 10.0.0.1 dev enp0s31f6 proto static
10.0.0.0/24 dev enp0s31f6 proto kernel scope link src 10.0.0.32
10.185.1.0/24 via 10.0.0.31 dev enp0s31f6 proto kernelp
```

  </div>
</div>

---

## Pod IP Address Management (IPAM)

- Determines how your pods get IPs, kiiinda like DHCP
- For simple use cases, it's a team effort between the control plane and the CNI

<div class="columns-2">
  <div>

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: kube-controller-manager-tccp
  namespace: kube-system
spec:
  hostNetwork: true
  containers:
  - command:
    - kube-controller-manager
    - --allocate-node-cidrs=true
    - --cluster-cidr=10.185.0.0/16
    - --service-cluster-ip-range=10.96.0.0/12
    image: registry.k8s.io/kube-controller-manager:v1.32.3
```

  </div>
  <div>

```yaml
apiVersion: v1
kind: Node
metadata:
  name: tc2
spec:
  podCIDR: 10.185.6.0/24
  podCIDRs:
  - 10.185.6.0/24
status:
  addresses:
  - address: 10.0.0.33
    type: InternalIP
  - address: tccp
    type: Hostname
```

  </div>
</div>

---

<!-- <!-- _class: title --> -->
<!---->
<!-- ![Netfilter packet flow](https://upload.wikimedia.org/wikipedia/commons/3/37/Netfilter-packet-flow.svg) -->
<!---->
<!-- --- -->
<!---->
<!-- <!-- _class: title invert --> -->
<!---->
<!-- Thankfully, the title said "introductory" -->
<!---->
<!-- --- -->

<!-- _class: title invert -->

## Services

---

## Services

<div class="columns-2">
  <div>

  - L3 load balancing, address stability, DNS
  - Different types
    - `ClusterIP`: Internal to the cluster
    - `LoadBalancer`: External to the cluster
    - `NodePort`, `ExternalName`
  - Load-balancing
    - `kube-proxy` (`iptables`, `ipvs`)
    - Others (`ipvs`, `ebpf`)
  - `ExternalIP`

  </div>
  <div>

```mermaid
flowchart LR
    subgraph node1 [Node 3]
    pod1[pod/my-app-w1312
    10.185.1.116
    ]
    end

    subgraph node2 [Node 2]
    direction LR
    pod2[pod/my-app-x7kv6
    10.185.3.47
    ]
    pod3[pod/my-app-s8fj7
    10.185.3.142
    ]
    end

    subgraph node3 [Node 1]
    direction LR
    podclient[pod/client
    10.185.5.163__
    ]
    pod4[pod/my-app-3k769
    10.185.5.57
    ]
    end

    service(svc/my-app
    10.96.142.37__
    )


    podclient --> service
    linkStyle 0 stroke-width:4
    service -.-> pod1
    service -.-> pod2
    service -.-> pod3
    service -.-> pod4
```

  </div>
</div>

---

## Service IPAM

<div class="columns-2">
  <div>

  - `ClusterIP`
  - The controller manager does it directly
    - Unless you specify it
    - DNS nameservers (like `kube-dns`)
  - Static-ish segment
    - `min(max(16, cidrSize / 16), 256)`
    - "never less than 16 or more than 256"
  - `LoadBalancer`
    - Your load balancer does it

  </div>
  <div>

```yaml
apiVersion: v1
kind: Service
metadata:
  name: my-app
spec:
  type: ClusterIP
  clusterIP: 10.96.142.37
  clusterIPs:
  - 10.96.142.37
  selector:
    app.kubernetes.io/name: some-app
  internalTrafficPolicy: Cluster
  ports:
  - # ...
```

  </div>
</div>

---

## Load-balancing with kube-proxy

<div class="columns-2">
  <div>

```mermaid
flowchart TB
    svc(service/my-app
    10.96.142.37
    )
    pod1[pod/my-app-s8fj7
    10.185.3.142
    ]
    pod2[pod/my-app-x7kv6
    10.185.5.163
    ]
    pod3[pod/my-app-w1312
    10.185.5.57
    ]
    svc --> pod1
    svc --> pod2
    svc --> pod3
```
  </div>
  <div style="margin-top: -2.5em">

```console
node# iptables-save | grep -e my-app
-A KUBE-SEP-4TW4UVGFYXXIZNKT -s 10.185.3.142/32 
    -m comment --comment "default/my-app:http"
    -j KUBE-MARK-MASQ
-A KUBE-SEP-4TW4UVGFYXXIZNKT -p tcp 
    -m comment --comment "default/my-app:http" 
    -m tcp -j DNAT --to-destination 10.185.3.142:80
-A KUBE-SEP-7CTMMFKMKDVRQ4L4 -s 10.185.5.163/32 
    -m comment --comment "default/my-app:http" 
    -j KUBE-MARK-MASQ
-A KUBE-SEP-7CTMMFKMKDVRQ4L4 -p tcp 
    -m comment --comment "default/my-app:http" 
    -m tcp -j DNAT --to-destination 10.185.5.163:80
-A KUBE-SEP-QGH4ZUOC5IHUAPOC -s 10.185.5.57/32 
    -m comment --comment "default/my-app:http" 
    -j KUBE-MARK-MASQ
-A KUBE-SEP-QGH4ZUOC5IHUAPOC -p tcp 
    -m comment --comment "default/my-app:http" 
    -m tcp -j DNAT --to-destination 10.185.5.57:80
-A KUBE-SERVICES -d 10.96.142.37/32 -p tcp 
    -m comment --comment "default/my-app:http cluster IP" 
    -m tcp --dport 80 -j KUBE-SVC-U6SGYQ6WMA5XVYIP
-A KUBE-SVC-U6SGYQ6WMA5XVYIP 
    -m comment --comment "default/my-app:http -> 10.185.3.142:80" 
    -m statistic --mode random --probability 0.33333333349 
    -j KUBE-SEP-4TW4UVGFYXXIZNKT
-A KUBE-SVC-U6SGYQ6WMA5XVYIP 
    -m comment --comment "default/my-app:http -> 10.185.5.57:80" 
    -m statistic --mode random --probability 0.50000000000 
    -j KUBE-SEP-QGH4ZUOC5IHUAPOC
-A KUBE-SVC-U6SGYQ6WMA5XVYIP 
    -m comment --comment "default/my-app:http -> 10.185.5.163:80" 
    -j KUBE-SEP-7CTMMFKMKDVRQ4L4
```

  </div>
</div>

---

## `LoadBalancer` services

<div class="columns-2">
  <div>

  - Services are useful to expose applications to the internet
  - `LoadBalancer` is the most common type
  - Services may also have `externalIPs`
  - Traffic is routed by means of `externalIPs`

  </div>
  <div style="margin-top: -2.5em">

```console
node# iptables-save | grep -e ...
-A KUBE-EXT-U6SGYQ6WMA5XVYIP 
    -j KUBE-SVC-U6SGYQ6WMA5XVYIP
-A KUBE-SERVICES -d 1.2.3.4/32 -p tcp 
    -m comment --comment "default/test-server:http external IP" 
    -m tcp --dport 80 -j KUBE-EXT-U6SGYQ6WMA5XVYIP
-A KUBE-SERVICES -d 10.96.142.37/32 -p tcp 
    -m comment --comment "default/test-server:http cluster IP" 
    -m tcp --dport 80 -j KUBE-SVC-U6SGYQ6WMA5XVYIP
-A KUBE-SVC-U6SGYQ6WMA5XVYIP 
    -m comment --comment "default/test-server:http -> 10.185.3.142:80" 
    -m statistic --mode random --probability 0.33 
    -j KUBE-SEP-4TW4UVGFYXXIZNKT
-A KUBE-SVC-U6SGYQ6WMA5XVYIP 
    -m comment --comment "default/test-server:http -> 10.185.5.57:80" 
    -m statistic --mode random --probability 0.5 
    -j KUBE-SEP-QGH4ZUOC5IHUAPOC
-A KUBE-SVC-U6SGYQ6WMA5XVYIP 
    -m comment --comment "default/test-server:http -> 10.185.5.163:80" 
    -j KUBE-SEP-7CTMMFKMKDVRQ4L4
```

  </div>
</div>

<div style="text-align: center">

```mermaid
flowchart LR
    subgraph node2 ["Node 2"]
    pod2[pod/my-app-w1312
    10.185.3.142
    ]
    end

    subgraph node3 ["Node 1"]
    direction LR
    pod4[pod/my-app-x7kv6
    10.185.5.57
    ]
    end

    service(service/my-app
    10.96.142.37
    1.2.3.4
    )

    internet[🌐 The Internet_] ==> router(🔄 Router_)

    router ==1.2.3.4--==> node3 ==> service ==> pod2
```

</div>

---

## Load balancing with MetalLB

<div class="columns-2">
  <div>

  - kube-proxy redirects `ClusterIPs` to pods
  - kube-proxy redirects `ExternalIPs` to pods
  - What are `ExternalIPs`?
    - Node IPs: Not really HA
    - Virtual IPs

  <br>

  - MetalLB deploys speakers on nodes
  - Speakers sync using gossip
  - Take turns announcing VIPs

  </div>
  <div>

```mermaid
 flowchart
    subgraph node1[Node 1]
    speaker1[pod/metallb-speaker-1]
    end

    subgraph node2[Node 2]
    speaker2[pod/metallb-speaker-2]
    end

    router(🔄 Router-)
    router --"Who has 1.2.3.4?_"--> node1
    router --"Who has 1.2.3.4?_"--> node2
    speaker1 --"
    I do!
    AA:BB:CC:DD:EE:FF-_
    "--> router
    speaker2 ~~~ router

    speaker1 <-.gossip.-> speaker2
```

  </div>
</div>

---

<!-- _class: title invert -->

## <span style="opacity: 0.2">It's always</span> DNS

---

## Cluster DNS (`kube-dns`)

<div class="columns-2">
  <div>

  - `kube-dns` is a K8s-aware nameserver
    - Based on CoreDNS
  - It can resolve **services** by name
  - Also for pods, if they opt-in
    - `spec.hostname`
    - Headless services
  - Before that...
    - What's `10.96.0.10`

  </div>
  <div>

```console
$ dig +short otlp.monit.svc.cluster.local
10.104.84.85

$ dig +short +search otlp.monit
10.104.84.85

$ cat /etc/resolv.conf
search ksm.svc.cluster.local svc.cluster.local cluster.local
nameserver 10.96.0.10
options ndots:5

$ dig +short +search otlp
# [empty response]
```

  </div>
</div>

---

## DNS: What's `10.96.0.10`?

<div class="columns-2">
  <div>

  - A convention the kubelet is aware of
  - Will populate `/etc/resolv.conf` with it
  - The Kubernetes way: Assumed to be reachable

  </div>
  <div style="opacity: 0.5">
  
  - Static-ish segment
    - `min(max(16, cidrSize / 16), 256)`
    - "never less than 16 or more than 256"
  
  </div>
</div>

<div class="columns-2">
  <div>

```yaml
apiVersion: v1
kind: Service
metadata:
  name: kube-dns
spec:
  type: ClusterIP
  clusterIP: 10.96.0.10
  clusterIPs:
  - 10.96.0.10
  selector:
    k8s-app: kube-dns
  ports:
  - name: dns
    port: 53
    protocol: UDP
```

  </div>
  <div>

```console
some-ksm-pod$ cat /etc/resolv.conf
search ksm.svc.cluster.local svc.cluster.local cluster.local
nameserver 10.96.0.10
options ndots:5
```

```yaml
# some-node# cat /var/lib/kubelet/config.yaml
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
clusterDNS:
- 10.96.0.10
clusterDomain: cluster.local
resolvConf: /etc/resolv-k8s.conf
```

  </div>
</div>

---

## How does DNS work?

```mermaid
---
title: ClusterIP services
---
flowchart LR
    subgraph node1 ["Node 1"]
    client[pod/client]
    end

    subgraph node2 ["Node 2"]
    kubedns[pod/coredns-mcj85]
    pod[pod/my-app-s8fj7]
    pod2[pod/my-app-w1312]
    end

    subgraph cp [Control plane]
    apiserver[API Server]
    end

    service(svc/my-app
    10.96.187.42
    )
    svckubedns(svc/kube-dns
    10.96.0.10
    )

    client -. "my-app.svc IN A?" .-> svckubedns
    svckubedns -. "my-app.svc IN A?" .-> kubedns
    kubedns -. "10.96.187.42__" .-> svckubedns -."10.96.187.42__".-> client

    kubedns -.service/my-app?.-> apiserver
    apiserver -."10.96.187.42__".-> kubedns

    client--> service --> pod
    service -.-> pod2

```

---

## How does DNS work?

```mermaid
---
title: Headless services
---
flowchart LR
    subgraph node1 ["Node 1"]
    client[pod/client]
    end

    subgraph node2 ["Node 2"]
    kubedns[pod/coredns-mcj85]
    pod[pod/my-app-s8fj7
    10.185.1.47
    ]
    pod2[pod/my-app-w1312
    10.185.1.116
    ]
    end

    subgraph cp [Control plane]
    apiserver[API Server]
    service(svc/my-app
    )
    end

    svckubedns(svc/kube-dns
    10.96.0.10
    )

    client -. "my-app.svc IN A?" .-> svckubedns
    svckubedns -. "my-app.svc IN A?" .-> kubedns
    kubedns -. "
    10.185.1.116___
    10.185.1.47_
    " .-> svckubedns -."
    10.185.1.116___
    10.185.1.47_
    ".-> client

    kubedns -.service/my-app?.-> apiserver
    apiserver -."
    10.185.1.116___
    10.185.1.47_
    ".-> kubedns

    client --> pod
    client -.-> pod2

```

---

<!-- _class: title invert -->

## Ingresses

---

## Ingresses

<div class="columns-2">
  <div>

  - L7 routing (host, path)
  - L7 load-balancing
    - Talk to endpoints, not services!
  - Implemented by ingress controllers
    - Ingress-nginx, contour, traefik
  - Terminate TLS for you
  - Many things integrate with them
    - ExternalDNS
    - Cert-manager

  </div>
  <div style="margin-top: -2.5em">

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: website
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod-nadia
spec:
  ingressClassName: nadia
  rules:
  - host: nadia.moe
    http:
      paths:
      - backend:
          service:
            name: website
            port:
              name: http
        path: /
        pathType: Prefix
  tls:
  - hosts:
    - nadia.moe
    - www.nadia.moe
    secretName: website-cert
status:
  loadBalancer:
    ingress:
    - ip: 2a01:4f8:10a:2ad9:ad1a::3
    - ip: 88.99.146.130
```

  </div>
</div>

---

## Ingress controllers

... are also services!

<div style="margin-top: -2em">

```mermaid
flowchart LR
    subgraph node1 ["Node 1"]
    ic[Ingress Controller]
    pod2[pod/website-56b8a]
    end

    subgraph node2 ["Node 2"]
    pod[pod/website-vh6gq]
    ic2[Ingress Controller]
    end

    subgraph cp [Control plane]
    apiserver[API Server]
    end

    icservice(Ingress controller SVC)


    internet[🌐 The Internet_] --🔒TLS- --> router(🔄 Router_)
    router --> node1 --> icservice --> ic --> pod
    linkStyle 0,1,2,3 stroke:green,stroke-width:3

    ic -.service/website?.-> apiserver
    apiserver -.pod/website-vh6gq
    pod/website-56b8a.-> ic
```

</div>

---

## What we've learned

- What containers, pods, and services are
- How pods get IPs and communicate, within the same node or across
- How services are the primary means of reaching your application
- How kube-proxy implements `ClusterIP` and `ExternalIP` services
- How MetalLB implements `LoadBalancer` services
- How ingress controllers work

---

<!-- _class: title invert -->

## Q&A

---

<!-- _class: title invert -->

## Thank you! 💙
