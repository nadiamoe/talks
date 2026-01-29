---
title: "How does Grafana Synthetic Monitoring work?"
abstract: |-
  Synthetic monitoring is just a fancy name for pinging your service every now and then and set off an alert if it doesn't respond. But, how does such a system work at scale? What if we want to do more than pinging? What if we want to run a browser?
  In this talk I will cover the internals of Grafana Synthetic monitoring: How it works, what architectural lessons we've learnt building it, and how it scales.
theme: default
class:
  - invert
paginate: true
footer: '🐙 PulpoCon 2025 - https://nadia.moe'
style: |
  /* Font Awesome 4 */
  @import 'https://maxcdn.bootstrapcdn.com/font-awesome/4.7.0/css/font-awesome.min.css';
  
  section {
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

# Título de la charla

---

<!-- _paginate: false -->
<!-- _class: title invert -->

# How does Grafana Synthetic Monitoring work?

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

  </div>
  <div style="text-align: center;">

  ![Avatar h:10em](nadia.gif)

  </div>
</div>

---

<!-- _class: title invert -->

# This talk contains no AI-generated content

All mistakes are due to 100% human, organic stupidity <img style="height: 1.1em; vertical-align: middle;" src="images/neocat_woozy.png">

---

## <i class="fa fa-calendar" aria-hidden="true"></i> Agenda

1. What's Synthetic Monitoring?
1. Grafana SM: Capabilities
1. APIs, agents, points of presence
1. SM API
1. SM Agent
1. What's Grafana k6?
1. How do we run k6?
1. How do we run k6 _at scale_?
1. Browsers
1. Crocochrome

---

## What's Synthetic Monitoring (SM)?

<div class="columns-2">
  <div>

  - Check your service periodically
    - Typical frequency is 5-10', or less often
    - More often? You want something else
  - Check how?
    - ICMP (ping)
    - TCP, TLS
    - HTTP (status code)
    - Run a small program (script)
    - Control a web browser

  </div>
  <div style="margin-top: -4em">

  ![Marketing SM picture](images/test-result-overview-1.png)

  ![Marketing SM picture](images/debugging-failed-checks-1.png)

  </div>
 </div> 

---

## What can Grafana SM do?

<div class="columns-2">
  <div>

  ![Screenshot 1](images/new-check-types.png)

  </div>
  <div style="margin-top: -3em;">
  
  ![Screenshot 2](images/new-check-http.png)
  
  </div>
</div>

---

## APIs, agents, points of presence

```mermaid
flowchart TD
    subgraph Grafana Cloud Cluster
        SecretsAPI
        mimir[Mimir]
        loki[Loki]
        SM-API --- mysql[(MySQL)]
    end

    subgraph POP Cluster
        synthetic-monitoring-agent <--Protobuf--> SM-API
        synthetic-monitoring-agent --HTTP POST--> mq-proxy
        synthetic-monitoring-agent --Metrics--> mimir
        synthetic-monitoring-agent --Logs--> loki
        synthetic-monitoring-agent ---> SecretsAPI
        subgraph k6 MQ subsystem
            mq-proxy --RPUSH--> redis[(redis)]
            mq-runner --BLPOP--> redis
            mq-runner <--exec--> k6
            style k6 stroke-dasharray:5 5
        end
    end

    Client --HTTP CRUD--> SM-API
```

---

## SM API

<div class="columns-2">
  <div>

  - Provides CRUD operations
  - Backed by an SQL database
  - Holds state for persistent conns
  - Bi-directional GRPC communications
    - Notifies agents of changes
    - Tells agents to run out-of-schedule
  - Does _not_ schedule runs
  - Does not deal with telemetry data

  </div>
  <div>

```mermaid
flowchart TD
    subgraph Grafana Cloud Cluster
        SM-API --- mysql[(MySQL)]
    end

    subgraph POP Cluster
      sm2[synthetic-monitoring-agent] <--Protobuf--> SM-API
    end

    Client --HTTP CRUD--> SM-API
```

  </div>
</div>

---

## SM Agent

<div class="columns-2">
  <div>

  - Persistent connection to API
    - Very resilient
  - Runs the checks
    - ICMP, TCP, HTTP, etc.
    - Also k6 and browser
  - Schedules the checks
    - Given frequency and timeout
    - 1000s of checks can run in parallel
  - In Grafana Cloud, is sharded per PoP
  - Sends Prometheus metrics and logs

  </div>
  <div>

```mermaid
flowchart TD
    subgraph Grafana Cloud Cluster
        mimir[Mimir]
        loki[Loki]
        SM-API
    end

    subgraph POP Cluster
        synthetic-monitoring-agent --HTTP POST--> k6[k6 MQ subsystem]
        synthetic-monitoring-agent <--Protobuf--> sm-proxy
        sm-proxy <--Protobuf--> SM-API
        synthetic-monitoring-agent --Metrics--> mimir
        synthetic-monitoring-agent --Logs--> loki
        style k6 stroke-dasharray:5 5
    end
```

  </div>
</div>

---

<!-- _class: title invert -->

# SM demo

<!-- Set up an HTTP check for the Pulpocon website -->

---

## Grafana k6

<div class="columns-2">
  <div>

  - Multi-purpose reliability testing tool
    - Very mature for performance/load testing
    - Emerging functional testing functionality
  - JS runtime with convenient APIs
  - Can control browsers (Chromium)

  </div>
  <div>

  <video 
    style="width: 100%;" 
    src="https://k6.io/static/home-page-main-30c6e72806506138b9bd44a2ab31a419.mp4"
    autoplay="on"
    loop="on">
  </video>

  </div>
</div>

---

<!-- _class: title invert -->

# k6 demo

<!-- Run premade script that checks something in the pulpocon website -->

---

## How SM agent runs k6 (simple version)

<div class="columns-2">
  <div>

  - Retrieves the k6 script
  - Writes it to a temporary file
  - Executes `k6 run ...`
  - Collects metrics and logs
  - Sends them to Grafana Cloud

  </div>
  <div>

  - This works well enough for single-tenants
  - Multiple k6 instances can run in parallel
    - k6 is not isolated
    - k6 can access the filesystem
    - Resource usage is unbound

  </div>
</div>

---

## How do we run k6 at scale?

<div class="columns-2">
  <div>

  - Local run replaced with HTTP request
  - Workers pick up work from the queue
    - One at a time
  - Response data sent back in HTTP response

  </div>
  <div>

```mermaid
  flowchart TD
    synthetic-monitoring-agent <--Protobuf--> SM-API
    synthetic-monitoring-agent --HTTP POST--> mq-proxy
        mq-proxy --RESP RPUSH--> redis[(redis)]
        runner1[mq-runner] --RESP BLPOP--> redis
```

  </div>
</div>

---

## How do we run k6 at scale?

<div class="columns-2">
  <div>

  - Synchronous HTTP API encapsulates complexity
    - mq-proxy does other things too
  - Message queues are self-balancing
    - No hash rings, no stateful balancers
  - Message queue on top of <strike>redis</strike> valkey
    - Battle-tested, mature libraries
    - Stateless _and_ HA
    - Homemade impl is documented in Go

  </div>
  <div>

```mermaid
  flowchart TD
    synthetic-monitoring-agent <--Protobuf--> SM-API
    synthetic-monitoring-agent --HTTP POST--> mq-proxy
        mq-proxy --RESP RPUSH--> redis[(redis)]
        runner1[mq-runner] --RESP BLPOP--> redis
```

  </div>
</div>

---

## How do we run k6 at scale?

<div class="columns-2">
  <div>

  - Homemade implementation
    - `RPUSH` and `BLPOP`
    - `replyTo`
    - `notAfter`
  - Key metrics:
    - Utilization
    - Lag
  - Autoscaled on utilization using KEDA
  - Thoroughly integration tested

  </div>
  <div>

```mermaid
  flowchart TD
    synthetic-monitoring-agent <--Protobuf--> SM-API
    synthetic-monitoring-agent --HTTP POST--> mq-proxy
        mq-proxy --RESP RPUSH--> redis[(redis)]
        runner1[mq-runner] --RESP BLPOP--> redis
```

  </div>
</div>

---

## Is it secure?

- Pods are resource-constrained (CPU/memory)
  - Prevents neighbors from being too noisy
- Any given pod is running one script
- Scripts run in a light sandbox
  - Leveraging unix primitives: chroot, ro filesystems, permissions
- Supervisor cleans up after each run

---

## Browsers

<div class="columns-2">
  <div>

  - k6 has an API to control Chromium
    - Uses CDP (Puppeteer, Playwright, Selenium)
  - Tell the browser to do things:
    - Navigate here, fill that, click there
  - Assert the result
    - Did the pop-up close?
    - Did the order complete?

  </div>
  <div>

  ```javascript
  import { browser } from 'k6/browser';

  export const options = {
    scenarios: {
      ui: {
        executor: 'shared-iterations',
        options: {
          browser: {
            type: 'chromium',
          },
        },
      },
    },
  };

  export default async function () {
    const page = await browser.newPage();

    try {
      await page.goto('https://pulpocon.es/');
      await page.screenshot({ path: 'screenshots/screenshot.png' });
    } finally {
      await page.close();
    }
  }
  ```

  </div>
</div>

---

<!-- _class: title invert -->

# k6 browser demo

<!-- Set up an HTTP check for the Pulpocon website -->

---

## How do we run browsers at scale

<div class="columns-2">
  <div>

  - `grafana/crocochrome` _sidecar_
    - Small service starts Chromium processes
    - Kills them when they are done.
    - No more than one browser at a time
  - Software graphics
  - Scales similarly well, more expensive

  </div>
  <div>

  <img
    style="width: 100%"
    src="https://raw.githubusercontent.com/grafana/crocochrome/refs/heads/main/logo.svg">

  </div>
</div>

---

## How do we run browsers at scale

<div style="width: 70%; margin: auto;">

```mermaid
  sequenceDiagram
    SM Agent->>MQ Proxy: Run this script
    MQ Proxy->>Redis: Store run request
    MQ Runner->>Redis: Retrieve run request
    MQ Runner->>Crocochrome: Start browser proc
    MQ Runner->>MQ Runner: k6 run ...
    MQ Runner->>Crocochrome: Kill browser proc
    MQ Runner->>Redis: Put result
    MQ Proxy->>Redis: Retrieve result
    MQ Proxy->>SM Agent: HTTP response
```

</div>

---

## 📝 Lessons learned

- Horizontal scaling is great, workload placing is a solved problem
- Autoscaling is great if you use the right metric
- Retrying accounts for unknown unknowns
- Stateless components are operational bliss
- Internet is lossy, degrading gracefully is important

---

<!-- _class: title invert -->

# Thank you! ❤️
