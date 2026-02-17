---
title: "Run your 3D printer in Kubernetes"
abstract: |-
  I run my 3D in Kubernetes, as-code and git versioned, and you can too! Say goodbye to your Raspberry Pets, lost configs, clunky updates, apt upgrade breaking your setup, and always out-of-date backups. Say hi to everything is versioned and tracked in git, one git revert away from mistakes.
  In this session I will showcase kubeklipper, a helm chart to run Klipper, Moonraker, a web frontend (Mainsail or Fluidd) and even a slicer all in your Kubernetes cluster.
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
  div.columns-2 > div:has(> p > img) {
    text-align: center;
  }

  /* Title slide does go centered */
  section.title {
    justify-content: center;
    text-align: center;
    font-size: 2.5em;
  }

  /* Title slide does go centered */
  section.centercontent table,
  section.centercontent img {
    margin: 0px auto; /* Modern marpit */
  }
  section.centercontent div {
    align-content: center; /* Modern marpit */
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

# Run your <i class="nf nf-md-printer_3d_nozzle"></i> in <i class="nf nf-md-kubernetes"></i>

<p style="font-size: 0.7em; opacity: 0.5; margin-top: 4em;">Nadia Santalla (she/her 🏳️‍⚧️)</p>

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

1. 🤷🏻‍♀️ Why?
1. 🤔 How?
1. 🚀 Future?

---

## Why should I do this?

<div style="text-align: center;">

<p style="background-image: url('images/rpi16gb.png'); background-repeat: no-repeat; background-position: center; font-size: 10em">&nbsp;</p>

<figcaption style="font-weight: light; opacity: 0.5; font-size: 0.8em;">https://www.raspberrypi.com/products/raspberry-pi-5/</figcaption>

</div>

---

## Why should I do this?

<div style="text-align: center;">

<p style="background-image: url('images/rpi16gb.png'); background-repeat: no-repeat; background-position: center; font-size: 10em">🚫</p>

<figcaption style="font-weight: light; opacity: 0.5; font-size: 0.8em;">https://www.raspberrypi.com/products/raspberry-pi-5/</figcaption>

</div>

---

<!-- _class: title invert -->

## <i class="nf nf-md-printer_3d_nozzle"></i> &nbsp; <i class="nf nf-fa-not_equal"></i> &nbsp; <i class="nf nf-fa-snowflake"></i>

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
