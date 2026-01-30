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
footer: '<img src="images/fosdem.png"> FOSDEM 2026 - https://nadia.moe'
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

# <strike>Running a highly available, ad-blocking, private DNS setup in Kubernetes</strike>

---

<!-- _paginate: false -->
<!-- _class: title invert -->

# Sick AF DNS

---

## <i class="nf nf-fa-address_book"></i> Who am I

<div class="columns-2">
  <div>

  - Nadia Santalla Fdez. (she/her 🏳️‍⚧️)
    - 🌐 https://nadia.moe
    - ✉ `mailto:nadia@nadia.moe`
  - Senior software engineer @ Grafana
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
1. Numbers <i class="nf nf-dev-grafana"></i>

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

<!-- _class: centercontent invert -->

## Why should I do this?

|  | Kubernetes | Pi in drawer |
|--|------------|--------------|
| HTTP Server | ✅ Your ingress controller | ❌ Config copied from a forum |
| OS | ✅ What your other nodes use | ❌ Debian with special settings |
| Backups | ✅ Backup controller | ❌ SD image made 2 years ago |
| Versioning | ✅ Git | ❌ `printer.cfg.old.working` |
| Rollout | ✅ Automatic | ❌ `scp ... && reboot` |
| Upgrades | ✅ Safe, reversible | ❌ Pray, reimage, lose tweaks |

---

## How do <i class="nf nf-md-printer_3d_nozzle"></i> work?

<div class="columns-2">
  <div>

  ![3DBenchy STL](images/benchy-stl.png)

  </div>
  <div>

  ![3DBenchy sliced](images/benchy-sliced.png)

  </div>
</div>

---

## How do <i class="nf nf-md-printer_3d_nozzle"></i> work?

<div class="columns-2">
  <div>

```gcode
G1 X147.503 Y150.818 E.02199
G1 X147.241 Y150.717 E.01223
G1 X146.741 Y150.65 E.02193
G1 X146.272 Y150.734 E.02069
G1 X146.325 Y150.316 E.01832
G1 X146.32 Y149.619 E.03029
G1 X146.254 Y149.025 E.02602
G1 X146.118 Y148.48 E.02437
G1 X145.929 Y147.972 E.02357
G1 X145.625 Y147.474 E.02535
G1 X145.284 Y147.094 E.02221
G1 X144.845 Y146.763 E.02391
G1 X144.373 Y146.547 E.02256
G1 X143.846 Y146.415 E.02363
G1 X143.34 Y146.352 E.02213
G1 X141.749 Y146.316 E.0692
G1 X141.313 Y146.362 E.01903
```

  </div>
  <div>

  ![Scope pulses](images/pulses.jpg)

  </div>
</div>

---

<!-- _class: centercontent invert -->

## How do <i class="nf nf-md-printer_3d_nozzle"></i> work? (Klipper version)

<div class="columns-3">
  <div>

```gcode
G1 X147.503 Y150.818 E.02199
G1 X147.241 Y150.717 E.01223
G1 X146.741 Y150.65 E.02193
G1 X146.272 Y150.734 E.02069
G1 X146.325 Y150.316 E.01832
G1 X146.32 Y149.619 E.03029
G1 X146.254 Y149.025 E.02602
G1 X146.118 Y148.48 E.02437
G1 X145.929 Y147.972 E.02357
G1 X145.625 Y147.474 E.02535
G1 X145.284 Y147.094 E.02221
G1 X144.845 Y146.763 E.02391
G1 X144.373 Y146.547 E.02256
G1 X143.846 Y146.415 E.02363
G1 X143.34 Y146.352 E.02213
G1 X141.749 Y146.316 E.0692
G1 X141.313 Y146.362 E.01903
```

  </div>
  <div style="text-align: center; font-size: 10em;">
    <i class="nf nf-md-server"></i>
  </div>
  <div>

  ![Scope pulses](images/pulses.jpg)

  </div>
</div>

---

## How does this work?

<div style="text-align: center;">

```mermaid
flowchart LR
  Webcam --USB--> Go2RTC

  subgraph Kubernetes
  Go2RTC
  Mainsail
  Klippy["Klippy & Moonraker"]
  Klippy --Volume--> SD@{ shape: cyl, label: "virtual_sdcard" }
  Klippy --ConfigMap--> CM@{ shape: doc, label: "printer.cfg" }
  end

  Browser --> Mainsail
  Browser --> Go2RTC
  Browser --> Klippy

  Klipper["Klipper (Fw)"] <--USB--> Klippy
```

</div>

---

<!-- _class: centercontent invert -->

## How can I try it?

<div style="height: 80%">
<h2 style="text-align: center"><i class="nf nf-md-github"></i> nadiamoe/kubeklipper</h2>
<h4 style="text-align: center">(Powered by: <i class="nf nf-md-github"></i> mkuf/prind)</h4>
</div>

---

## The future

- Print status as Printer CR
- Avoid interrupting prints
- First-class multi-printer support
- Provisioned O11y (<i class="nf nf-dev-grafana"></i>, <i class="nf nf-dev-prometheus"></i>)
- Firmware flashing? (Bold)
- Web slicer? (Dreaming)

<br>

### Get in touch

`mailto:nadia@nadia.moe`

---

<!-- _class: title invert -->

# Thank you! ❤️

<h6 style="text-align: center"><i class="nf nf-md-github"></i> nadiamoe/kubeklipper</h4>
<h6 style="text-align: center"><i class="nf nf-md-github"></i> mkuf/prind</h4>
<h6 style="text-align: center"><i class="nf nf-md-email"></i> nadia@nadia.moe</h4>
