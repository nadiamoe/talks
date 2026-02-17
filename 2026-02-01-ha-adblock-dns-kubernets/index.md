---
title: "Running a highly available, ad-blocking, private DNS setup in Kubernetes"
abstract: |-
  DNS is the most critical service that runs on small, client-focused networks. Hosting your own DNS unlocks interesting possibilities: Lower latencies, caching, DHCP hostname integration, and ad and malware blocking just to name a few. However, it also comes with great responsibility: For clients, if DNS is down, the internet is down.
  In this session we will explore how we can have all those delightful features while maintaining resiliency and zero-downtime upgrades, using Kubernetes as a platform. We will cover well-established, open source projects such as dnsmasq and dnscrypt-proxy, explaining what they are, how they work, and how to compose them.
  In the platform side of things, we will use Kubernetes and metallb to provide self-healing, as-code infrastructure and layer 3 failover respectively. Prior experience with Kubernetes is not required to get the most out of this session.
theme: default
class:
  - invert
paginate: true
footer: |-
  <img src="images/fosdem.png"> <strong>FOSDEM</strong><span style="color: purple">'26</span> - https://nadia.moe
style: |
  /* Nerdfonts */
  @import 'assets/webfont.css';

  /* Fira Sans, ensure PDF renderer has it */
  @font-face {
    font-family: 'Fira Sans';
    src: url('fonts/FiraSans-Regular.woff2') format('woff2');
  }

  body {
    font-family: 'Fira Sans', 'Open Sans'
  }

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
  div.columns-3 {
    display: grid;
    grid-template-columns: repeat(3, minmax(0, 1fr));
    gap: 0.6rem;
  }

  /* Title slide does go centered */
  section.title {
    justify-content: center;
    text-align: center;
    font-size: 2.5em;
  }

  /* If section has the centercontent class, center the wrapping div inside it. */
  div.centered {
    align-content: center; /* Modern marpit */
  }
  div.icentered {
    text-align: center;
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

# Running a highly available, ad-blocking, private DNS setup in Kubernetes

---

<!-- _paginate: false -->
<!-- _class: title invert -->

# Cool Overengineered DNS setup

---

## <i class="nf nf-fa-address_book"></i> Who am I

<div class="columns-2">
  <div>

  - Nadia Santalla (she/her 🏳️‍⚧️)
    - 🌐 https://nadia.moe
    - ✉ `mailto:nadia@nadia.moe`
  - Senior software engineer @ <i class="nf nf-dev-grafana"></i> Grafana Labs
  - I read books and collect machine tools
  - ❤️ All things infrastructure

  </div>
  <div style="text-align: center;">

  ![Avatar h:10em](images/nadia.gif)

  </div>
</div>

<!-- --- -->
<!---->
<!-- <!-- _class: title invert --> -->
<!---->
<!-- # This talk contains no AI-generated content -->
<!---->
<!-- All mistakes are due to 100% human, organic stupidity <img style="height: 1.1em; vertical-align: middle;" src="images/neocat_woozy.png"> -->

---

## <i class="nf nf-fa-calendar" aria-hidden="true"></i> Agenda

1. <i class="nf nf-md-elephant"></i> in <i class="nf nf-md-door_open"></i>
1. <i class="nf nf-md-format_list_checkbox"></i> Wishlist
1. Why <i class="nf nf-md-kubernetes" aria-hidden="true"></i> ?
1. How <i class="nf nf-md-kubernetes" aria-hidden="true"></i> ? (metallb)
1. DHCP (dnsmasq)
1. Upstream (dnscrypt-proxy)
1. Kubernetes (stateless-dns)
1. Caching (dnsmasq)
<!-- 1. Numbers <i class="nf nf-dev-grafana"></i> -->

---

## PiHole?

<div style="text-align: center;">

![pi-hole](images/Pi-hole_vector_logo.svg)

<figcaption style="font-weight: light; opacity: 0.5; font-size: 0.7em;">(c) https://pi-hole.net/</figcaption>

</div>

---

## <i class="nf nf-md-format_list_checkbox"></i> Wishlist

<div class="columns-2">
  <div>

  - Block ads
    - Exploitative
    - Malware vector
  - Be fast
    - TTR weights a lot
  - Be private
    - ISP DNS are questionable
    - Unencrypted DNS is dubious

  </div>
  <div>

  - Be flexible
    - Unblock this or that
    - DHCP integration
    - Other NS integration
  - Be reliable
    - DNS down = No internet
    - Updates need to happen

  </div>
</div>

---

## <i class="nf nf-md-car_sports"></i> Spoiler

<div class="icentered">

```mermaid
flowchart TD
    Pods(K8s pods) --> CoreDNS[
        CoreDNS
        10.96.0.10
    ]
    Node(K8s nodes) --> dnsmasqdns[
        dnsmasq-dns
        10.0.0.15
    ]@{shape: procs}
    CoreDNS --> dnsmasqdns
    dnsmasqdns --*.terabox.moe--> externaldns[
        external-dns
        10.0.0.14
    ]
    dnsmasqdns --All--> dnscryptproxy[
        dnscrypt-proxy
        10.0.0.13
        10.96.0.5
    ]@{shape: procs}
    dnsmasqdns --All (fallback)--> 9.9.9.9
    dnsmasqdns --*.curry--> dnsmasqdhcp[
        dnsmasq-dhcp
        10.0.0.30
    ]
    Others[Other devices] --> dnsmasqdns
```

</div>

---

## Why <i class="nf nf-md-kubernetes" aria-hidden="true"></i> ?

<!-- <div style="font-size: 10em;" class="icentered"> -->
<!---->
<!--   <span style="vertical-align: -0.1em">🤔</span> <i class="nf nf-md-kubernetes" aria-hidden="true"></i> -->
<!---->
<!-- </div> -->

<div class="columns-2">
  <div>
  
  - Failover & HA for free
    - Zero downtime rolling updates
    - For both containers and nodes
  - Gitops for free
    - DNS records versioned and as text
  - Easy o11y
    - Toss exporter, prometeheus SD
  - Self-documenting
    - 4 nameservers talking to each other
  - Already there

  </div>
  <div class="icentered" style="font-size: 10em;">
    🤔
  </div>
</div>

---

## ![Metallb logo](images/MetalLB.svg) MetalLB ♥

<div class="columns-2">
  <div>

  - Layer 3 failover
  - Nameserver becomes a VIP

  </div>
  <div>

  - HA for free
  - ☑ Be reliable

  </div>
</div>

<div class="icentered">

```mermaid
sequenceDiagram
    Client->>Broadcast: Who has 10.0.0.15?
    node1<<->>node2: gossip
    node1->>Client: 10.0.0.15 is at 00:00:00:no:de:1
    Client->>node1: A tc2.curry ?
    node1->>Client: tc2.curry IN A 10.0.0.33
```
</div>

---

## ![logo](images/dnsmasq.png) dnsmasq for DHCP

<div class="columns-2">
  <div>

  - Every network needs a DHCP server
  - We're using dnsmasq somewhere else
  - dnsmasq is nice
  - DHCP/dns integration

  </div>
  <div>

  - Some paper cuts
    - `/var/lib/misc/dnsmasq.leases`
    - `hostNetwork`
  - Pinned to a node

  </div>
</div>

---

## ![dnscrypt-proxy-logo](images/dnscrypt-logo.svg) DNSCrypt proxy as upstream

<div class="columns-2">
  <div>

  - Presents as a DNS server (UDP/53)
  - Queries upstreams using dnscrypt
  - Self-refreshing list of resolvers
  - Automatically picks fastest

  </div>
  <div>

  ![dnscrypt-banner](images/dnscrypt-banner.png)

  <span style="font-size: 0.7em; opacity: 0.5;">https://github.com/DNSCrypt/dnscrypt-proxy</span>

  </div>
</div>

---

## Stateles-dns cluster services outside of the cluster

<div class="columns-2">
  <div>

  - External DNS meets PowerDNS
    - And it's stateless!
    - Ephemeral SQLite DB
  - Authoritative NS for out-of-cluster clients
    - Exposes Ingresses and LoadBalancers
  - <i class="nf nf-md-github"></i> [txqueuelen/stateless-dns](https://github.com/txqueuelen/stateless-dns)

  </div>
  <div>

  ![External-dns h:10em](images/external-dns.png)
  ![Powerdns](images/powerdns-header-logo.png)

  </div>
</div>

---

## What we got so far

<div class="centered icentered" style="margin-top: 3em;">

```mermaid
flowchart TD
    externaldns[
        external-dns
        10.0.0.14
    ]
    dnscryptproxy[
        dnscrypt-proxy
        10.0.0.13
        10.96.0.5
    ]@{shape: procs}
    dnsmasqdhcp[
        dnsmasq-dhcp
        10.0.0.30
    ]
```

</div>

---

## ![logo](images/dnsmasq.png) dnsmasq for caching

<div class="columns-2">
  <div>

  - dnsmasq is a caching nameserver
    - Flexible and efficient

  </div>
  <div>

  - Can be fed host denylists
  - Can route requests to other NSs

  </div>
</div>

<div class="icentered">

```mermaid
flowchart TD
    dnsmasqdns[
        dnsmasq-dns
        10.0.0.15
    ]@{shape: procs}
    dnsmasqdns --*.terabox.moe--> externaldns[
        external-dns
        10.0.0.14
    ]
    dnsmasqdns --All--> dnscryptproxy[
        dnscrypt-proxy
        10.0.0.13
        10.96.0.5
    ]@{shape: procs}
    dnsmasqdns --All (fallback)--> 9.9.9.9
    dnsmasqdns --*.curry--> dnsmasqdhcp[
        dnsmasq-dhcp
        10.0.0.30
    ]
    Others[Other devices] --> dnsmasqdns
```

</div>

---

## ![logo](images/dnsmasq.png) dnsmasq for caching

<div class="columns-2">
  <div>

```ini
# Never forward k8s names
local=/local/
local=/svc/
local=/svc.cluster/
local=/svc.cluster.local/

server=/curry/10.0.0.30#5353
server=/terabox.moe/10.0.0.14
server=/use-application-dns.net/

# Use upstream servers in strict priority order
strict-order
# dnscrypt-proxy svc with fixed clusterIP
server=10.96.0.5
# quad9 as fallback
server=9.9.9.9
```

  </div>
  <div>

```ini
# Aggressively retry if we don't get a response 
# within 100ms, up to 1000ms.
# dnsmasq applies exponential backoff.
fast-dns-retry=100,1000

cache-size=16384
no-negcache

# Be kind
bogus-priv
domain-needed

# K8s trash
no-hosts
# Include blocklist
addn-hosts=/dnsmasq/adblock.hosts
```

  </div>
</div>

---

## ![logo](images/dnsmasq.png) dnsmasq for caching

- Can dnsmasq download blocklists from the internet?

```yaml
containers:
- name: adblock-downloader
  image: ghcr.io/nadiamoe/dnsmasq:v2.91-r0-bdd07fc
  command:
    - /bin/sh
  args:
    - -c
    - |-
      while [ true ]; do
        wget --no-verbose -O - "$ABD_URL" > /dnsmasq/adblock.hosts \
          && killall -HUP dnsmasq \
          && sleep 8h || ( echo "Failed to download blocklist, retrying..." && sleep $(( 5 + $RANDOM % 10 )) )
      done

```

---

## 🥴 `no-resolv` or die recursing

<div class="icentered">

```mermaid
flowchart LR
  pod(
    K8s Pod
    dnsmasq
  ) --Mounts--> resolvconf[
    Host
    /etc/resolv.conf
  ]@{shape: doc}
  Host --> resolvconf
  resolvconf --References-->pod
```

</div>

---

## <i class="nf nf-md-camera"></i> The full picture again

<div class="icentered">

```mermaid
flowchart TD
    Pods(K8s pods) --> CoreDNS[
        CoreDNS
        10.96.0.10
    ]
    Node(K8s nodes) --> dnsmasqdns[
        dnsmasq-dns
        10.0.0.15
    ]@{shape: procs}
    CoreDNS --> dnsmasqdns
    dnsmasqdns --*.terabox.moe--> externaldns[
        external-dns
        10.0.0.14
    ]
    dnsmasqdns --All--> dnscryptproxy[
        dnscrypt-proxy
        10.0.0.13
        10.96.0.5
    ]@{shape: procs}
    dnsmasqdns --All (fallback)--> 9.9.9.9
    dnsmasqdns --*.curry--> dnsmasqdhcp[
        dnsmasq-dhcp
        10.0.0.30
    ]
    Others[Other devices] --> dnsmasqdns
```

</div>

---

## <i class="nf nf-md-reload_alert"></i> Dependency loop?

<div class="columns-2">
  <div>

  - Does this setup bootstrap cold?
    - No
  - Does it matter?
    - Also no (probably)
  - Container image cache does a great job
    - `imagePullPolicy: Always` is a crime
  - Redundancy helps a lot
    - <i class="nf nf-md-github"></i> [spegel-org/spegel](https://github.com/spegel-org/spegel)
  - CP toleration/affinity

  </div>
  <div>

```mermaid
flowchart TD
    Pods(K8s pods) --> CoreDNS[
        CoreDNS
        10.96.0.10
    ]
    Node(K8s nodes) --> dnsmasqdns[
        dnsmasq-dns
        10.0.0.15
    ]@{shape: procs}
    CoreDNS --> dnsmasqdns
    dnsmasqdns --*.terabox.moe--> externaldns[
        external-dns
        10.0.0.14
    ]
    dnsmasqdns --All--> dnscryptproxy[
        dnscrypt-proxy
        10.0.0.13
        10.96.0.5
    ]@{shape: procs}
    dnsmasqdns --All (fallback)--> 9.9.9.9
    dnsmasqdns --*.curry--> dnsmasqdhcp[
        dnsmasq-dhcp
        10.0.0.30
    ]
    Others[Other devices] --> dnsmasqdns
```

  </div>
</div>

---

## <i class="nf nf-md-noodles"></i> Takeaways

- DNS is really composable, and you can make cool setups
- Kubernetes ecosystem offers HA and failover at a low cost
- Self-documenting, git-versioned infrastructure is priceless
- Brain is finite, reusing knowledge is a superpower

---

<!-- _class: title invert -->

# Thank you! ❤️

