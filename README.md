# Project Introduction

## Local k3s deployment (non-AWS)

This repository is configured for a single-node k3s cluster on WSL2, using Envoy Gateway, GHCR images, and `localtest.me` hostnames. The shared `main-gateway` serves HTTP on port 80; TLS and cloud DNS are not used.

The local configuration replaces AWS EKS/VPC/bastion Terraform, ALB/TargetGroupConfiguration resources, Route53/ExternalDNS, and EBS storage with Envoy Gateway HTTPRoutes, GHCR images, and k3s `local-path` storage. ArgoCD is reached at `argocd.localtest.me`; the Boutique app is at `app.localtest.me`.

# Intro to Online Boutique App

This is a type of e-commerce platform, but unlike Amazon-type stores, it focuses on:

- **Niche or curated products**
- **Unique / limited collections**
- **Strong brand identity & style**

Think of it as a **digital version of a small, stylish fashion store**.

But from a **technical perspective**, modern boutique apps are **not built as a single application**.

They are built using **Microservices Architecture**.

> [!TIP]
># What is Microservices?
>
>**Microservices** is an architectural style where an application is broken into **small, independent services**, and each service:
>
>- Handles a **specific business function**
>- Runs independently
>- Communicates via APIs
>
>👉 Instead of one big application (monolith), you have **multiple small services working together**.
>
>---
>
># Online Boutique = Microservices in Action
>
>This online boutique app is made up of multiple services like:
>
>### 🧾 Product Catalog Service
>
>- Manages product list, categories, pricing
>
>### 🛒 Cart Service
>
>- Handles user cart (add/remove items)
>
>### 💳 Payment Service
>
>- Processes payments (UPI, cards)
>
>### 📦 Order Service
>
>- Manages order lifecycle
>
>### 👤 Frontend Service
>
>- Authentication & profiles
>
>### 🚚 Shipping Service
>
>- Delivery tracking & logistics
>
>### Etc..
>
>---
>
># How These Services Communicate
>
>- REST APIs (HTTP)
>- gRPC (faster internal communication)
>- Message queues (Kafka / RabbitMQ)
>
>👉 Example:
>
>- Cart service → calls Product service
>- Order service → calls Payment service
>
>---
>
># Monolith vs Microservices
>
>### Monolithic App ❌
>
>- Everything in one codebase
>- Hard to scale
>- Single failure affects whole system
>
>### Microservices App ✅
>
>- Independent services
>- Easy to scale
>- Fault isolation
>
>👉 That’s why modern apps (like boutique apps) >use microservices.


# **Architecture**

**Online Boutique** is composed of 11 microservices written in different languages that talk to each other over gRPC.

![image.png](docs/images/Architecture01.png)

| **Service** | **Language** | **Description** |
| --- | --- | --- |
| [frontend](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/frontend) | Go | Exposes an HTTP server to serve the website. Does not require signup/login and generates session IDs for all users automatically. |
| [cartservice](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/cartservice) | C# | Stores the items in the user's shopping cart in Redis and retrieves it. |
| [productcatalogservice](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/productcatalogservice) | Go | Provides the list of products from a JSON file and ability to search products and get individual products. |
| [currencyservice](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/currencyservice) | Node.js | Converts one money amount to another currency. Uses real values fetched from European Central Bank. It's the highest QPS service. |
| [paymentservice](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/paymentservice) | Node.js | Charges the given credit card info (mock) with the given amount and returns a transaction ID. |
| [shippingservice](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/shippingservice) | Go | Gives shipping cost estimates based on the shopping cart. Ships items to the given address (mock) |
| [emailservice](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/emailservice) | Python | Sends users an order confirmation email (mock). |
| [checkoutservice](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/checkoutservice) | Go | Retrieves user cart, prepares order and orchestrates the payment, shipping and the email notification. |
| [recommendationservice](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/recommendationservice) | Python | Recommends other products based on what's given in the cart. |
| [adservice](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/adservice) | Java | Provides text ads based on given context words. |
| [loadgenerator](https://github.com/SanthoshBR-30/gitops-microservices-k3s/blob/main/src/loadgenerator) | Python/Locust | Continuously sends requests imitating realistic user shopping flows to the frontend. |

Screenshots:

![image.png](docs/images/Screenshot01.png)

---

**Most services are stateless**, and **only the cart uses persistence (Redis)**. Let’s break it down cleanly.

# How data works in `microservices-demo`

This project is **designed** to:

- Demonstrate **microservice communication**
- Be **easy to deploy anywhere**
- Avoid complex database ops

So it uses **minimal persistence** on purpose.

---

## Service-by-Service Data Breakdown

### ✅ **cartservice** → ✔️ HAS persistence

**Storage used:**

- **Redis**

**What’s stored:**

- User cart items
- Quantity, product IDs

**Why Redis?**

- Fast
- Simple
- Easy to reset
- No schema complexity

📌 In Kubernetes:

- Redis runs as a pod (or StatefulSet)
- Cart data is lost if Redis is deleted (by default)

---

### ❌ **orders / checkout** → NO real database

There is **NO dedicated “orders database”**.

**checkoutservice:**

- Aggregates data from:
    - cartservice
    - paymentservice
    - shippingservice
    - emailservice
- Simulates order placement
- Does **not persist orders**

👉 This is **by design**, to keep the demo lightweight.

---

### ❌ **productcatalogservice**

**Storage:**

- Static JSON file
- Loaded into memory at startup

**No DB**

- Products reset on restart

---

### ❌ **recommendationservice**

**Storage:**

- Stateless
- Generates recommendations dynamically

---

### ❌ **paymentservice**

**Storage:**

- None
- Fake payment processor

---

### ❌ **shippingservice**

**Storage:**

- None
- Simulated shipping cost logic

---

### ❌ **emailservice**

**Storage:**

- None
- Just logs “email sent”

---

### ❌ **adservice**

**Storage:**

- In-memory ad data
- No persistence

---

### ❌ **frontend**

**Storage:**

- Stateless
- Just UI + API calls

---

### ❌ **currencyservice**

**Storage:**

- Static exchange rates
- In-memory only

---

## SUMMARY TABLE

| Service | Persistent Storage | Type |
| --- | --- | --- |
| cartservice | ✅ Yes | Redis |
| checkoutservice | ❌ No | Stateless |
| productcatalogservice | ❌ No | In-memory JSON |
| recommendationservice | ❌ No | Stateless |
| paymentservice | ❌ No | Fake |
| shippingservice | ❌ No | Fake |
| emailservice | ❌ No | Fake |
| adservice | ❌ No | In-memory |
| frontend | ❌ No | Stateless |
| currencyservice | ❌ No | In-memory |
| loadgenerator | ❌ No | Stateless |

---

> “The demo intentionally keeps most services stateless to simplify deployment and focus on platform concerns like CI/CD, observability, scaling, and networking.”
> 

---

# Project Architecture

![Gitops Project.gif](docs/images/Gitops_Project.gif)

![Gitops Project.drawio.png](docs/images/Gitops_Project.png)
---
---
---
---
# Implementation

This repository is configured for the local k3s environment described at the top of this README. It assumes k3s, Envoy Gateway, Argo CD, and the shared `main-gateway` are already installed. Images are pulled from GHCR; create the `ghcr-creds` Secret in namespace `argocd` out of band if the packages are private. Never commit registry credentials.

To register the Boutique application with Argo CD:

```bash
kubectl apply -f argocd/argocd-apps/boutique-app.yaml
```

The Argo CD Application tracks this repository's `main` branch and deploys the root Kustomize configuration into `boutique-app`. The app HTTPRoute is included with those manifests and uses the existing `main-gateway`.

Grafana, Prometheus, and Kibana routes are separate manifests under `observability/`; apply them only when those services are installed in the indicated namespaces. `gateway-api-manifests/` defines the expected shared GatewayClass and Gateway for reference, but this local setup already provides them.

## Deploy ArgoCD

Docs: [https://artifacthub.io/packages/helm/argo/argo-cd](https://artifacthub.io/packages/helm/argo/argo-cd) 

**Add ArgoCD repo**

```bash
helm repo add argo https://argoproj.github.io/argo-helm
```

Get the values:

```bash
helm show values argo/argo-cd --version 9.4.0 > argocd-values-9.4.0.yaml
```

Modify the values file:

Add this ”`server.insecure: true`”  line explicitly :

For the local HTTP Gateway, ArgoCD runs in insecure mode behind the shared Envoy Gateway.

```bash
  params:
    # -- Create the argocd-cmd-params-cm configmap
    # If false, it is expected the configmap will be created by something else.
    create: true
    server.insecure: true
```

Add this `kustomize.buildOptions: "--enable-helm` line in the `config` section as Kustomize is require to combine the helm values and manifest file.

- Helm support inside Kustomize is considered an **unsafe plugin**, so it is disabled.
- You must explicitly allow it.

```bash
configs:
  # General Argo CD configuration. Any values you put under `.configs.cm` are passed to argocd-cm ConfigMap.
  ## Ref: https://github.com/argoproj/argo-cd/blob/master/docs/operator-manual/argocd-cm.yaml
  cm:
    # -- Create the argocd-cm configmap for [declarative setup]
    create: true
    kustomize.buildOptions: "--enable-helm"

```

```bash
  httproute:
    # -- Enable HTTPRoute resource for Argo CD server (Gateway API)
    enabled: false
    # -- Additional HTTPRoute labels
    labels: {}
    # -- Additional HTTPRoute annotations
    annotations: {}
    # -- Gateway API parentRefs for the HTTPRoute
    ## Must reference an existing Gateway
    # @default -- `[]` (See [values.yaml])
    parentRefs:
      - name: main-gateway
        namespace: envoy-gateway-system
        sectionName: http
    # -- List of hostnames for the HTTPRoute
    # @default -- `[]` (See [values.yaml])
    hostnames:
      - argocd.localtest.me
    # -- HTTPRoute rules configuration
    # @default -- `[]` (See [values.yaml])
    rules:
      - matches:
          - path:
              type: PathPrefix
              value: /
```

Install the chart:

```bash
helm upgrade --install argocd argo/argo-cd -n argocd -f argocd-values-9.4.0.yaml --version 9.4.0 --create-namespace
```

The local route is maintained separately at `argocd/httproute.yaml`; no cloud target-group configuration is needed.

Access directly in the browser:

```bash
http://argocd.localtest.me
```

To get the password and user:

```bash
#get auto generated password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

```bash
user:admin
```

You can change the auto generated password.

Login → User info → Update Password

## Now Lets set up the CI part in Github Action.

Initially, the Helm chart was structured as a single monolithic repository, without separation for individual microservices. To improve modularity and enable an efficient CI/CD workflow, I pulled the official Docker images for each service and stored them in GitHub Container Registry. I then updated the Helm templates to reference these images, packaged the chart, and pushed it to GitHub Container Registry. This setup ensures a streamlined and scalable CI/CD process tailored to our microservices architecture.

Once you have the images in the github packages, connect them to the repository.

So that it shows up and linked to your repo like this.

![image-magik.png](docs/images/image-magik.png)

Go to the image →Package Setting, and give permission to the repo to run action.

When you gave **Write access** under:

👉 **Package**

You allowed:

> “This repository is allowed to push/pull this package.”
> 

Think of it as:

👉 **Door access to the building**

Without it → push fails even if workflow has write permission.

![image.png](docs/images/image.png)

Add the repository

![image.png](docs/images/image%201.png)

Give the package write permission.

![image.png](docs/images/image%202.png)

As the permission is set now. We will add the workflow files now.

Create a directory at the root level of the repo.

```bash
mkdir -p .github/workflows
```

Inside the `workflows` create two config file.


> [!NOTE]
>These files are already available in the github repo. You just need to modify them and use them as per your need.


**`microservice-ci.yaml`**

```bash
name: Microservice CI

on:
  workflow_call:
    inputs:
      service:
        required: true
        type: string

jobs:
  build:
    runs-on: ubuntu-latest
    env:
      IMAGE_NAME: ghcr.io/${{ github.repository_owner }}/microservices-demo/${{ inputs.service }}:sha-${{ github.sha }}

    steps:
      # -------------------
      # Checkout source
      # -------------------
      - name: Checkout code
        uses: actions/checkout@v4

      # -------------------
      # Docker Buildx (cache support)
      # -------------------
      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3

      # -------------------
      # Login to GHCR
      # -------------------
      - name: Login to GHCR
        uses: docker/login-action@v3
        with:
          registry: ghcr.io
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}

      # -------------------
      # Build Docker image (cached)
      # -------------------
      - name: Build Image
        run: |
          docker build \
            --cache-from=type=gha \
            --cache-to=type=gha,mode=max \
            -t $IMAGE_NAME \
            ./src/${{ inputs.service }}

      # -------------------
      # Security Scan (before push)
      # -------------------
      - name: Run Trivy Scan
        uses: aquasecurity/trivy-action@0.20.0
        with:
          scan-type: image
          image-ref: ${{ env.IMAGE_NAME }}
          severity: HIGH,CRITICAL
          exit-code: 0
          vuln-type: os,library

      # -------------------
      # Push image (only if scan passes)
      # -------------------
      - name: Push Image
        run: |
          docker push $IMAGE_NAME
```

> [!TIP]
>
>### In the trivy scan part:
>
>The exit-code is set to 0 intentionally just to pass the build. But its recommended to set to it 1. so that -
>
>- If ANY HIGH or CRITICAL vulnerability is found → **fail the pipeline immediately.**
>- This is actually **best practice for financial / security-heavy companies.**

> [!NOTE] 
>You will get the scan report whether its set to 0 or 1.



**`ci-trigger.yaml`**

```bash
name: Microservices Trigger CI

on:
  push:
    branches: [ main ]
    paths:
      - "src/**"

permissions:
  contents: read
  packages: write

jobs:
  # -------------------------------
  # Job 1: Detect changed services
  # -------------------------------
  detect-changes:
    runs-on: ubuntu-latest
    outputs:
      services: ${{ steps.changed.outputs.services }}

    steps:
      - name: Checkout repo
        uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Detect changed services
        id: changed
        run: |
          SERVICES=$(git diff --name-only ${{ github.event.before }} ${{ github.sha }} \
            | grep '^src/' \
            | cut -d'/' -f2 \
            | sort -u \
            | jq -R -s -c 'split("\n")[:-1]')

          echo "Detected services: $SERVICES"
          echo "services=$SERVICES" >> $GITHUB_OUTPUT

  # --------------------------------------------------
  # Job 2: Call reusable workflow (matrix per service)
  # --------------------------------------------------
  build-and-push:
    needs: detect-changes
    if: needs.detect-changes.outputs.services != '[]'

    strategy:
      fail-fast: false
      matrix:
        service: ${{ fromJson(needs.detect-changes.outputs.services) }}

    # 🚨 IMPORTANT:
    # Reusable workflows are called at JOB level
    uses: ./.github/workflows/microservice-ci.yaml

    with:
      service: ${{ matrix.service }}
```


> [!NOTE]
>Here the permission in the file is different than the package permission which we set in the console in the previous step.
>
>This controls what the **GITHUB_TOKEN is allowed to do.**
>
>Think of it as:
>
>👉 **Keycard permissions**
>
>Even if the door is open…
>
>If your keycard is read-only → you still cannot enter.


Now push the codes to the repo and try if the CI part is working.

Change something in the microservices `src/` files . Then it should trigger the action immediately.

Check the build success message.

# Now Lets Move to the CD part.

In the earlier step we have installed and exposed the argocd. 

Our application code , helm chart and Helm values are already in the repo.

The current root `kustomization.yaml` renders the in-repository Helm chart and the app HTTPRoute. The route at `microservices-extra-kube-manifests/HTTProute.yaml` sends `app.localtest.me` to the frontend Service through the shared `main-gateway`; no cloud-specific target-group resource is required.

> [!TIP]
>
>## What Actually Happens Behind the Scenes
>
>When you create an Argo CD Application that points to a Kustomize directory:
>
>1. Argo CD repo-server clones your Git repo.
>2. It detects `kustomization.yaml`.
>3. Runs something equivalent to `kustomize build .`
>4. Sends the rendered manifests to the Kubernetes API.
>
>👉 All of this happens **inside the Argo CD pod**, not your cluster nodes.
>


## Create our Argocd App

Create the argo app manifest and place it inside the `argocd/argocd-apps` directory fto organise better.

**`boutique-app.yaml`**

```bash
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: boutique-app
  namespace: argocd
spec:
  project: default

  source:
    repoURL: https://github.com/SanthoshBR-30/gitops-microservices-k3s.git
    targetRevision: main
    path: .

  destination:
    server: https://kubernetes.default.svc
    namespace: boutique-app

  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
```

Now apply the file:

```bash
kubectl apply -f boutique-app.yaml
```

Check the ArgoCD UI you should see the app visible there. And all Synced.

![image.png](docs/images/image%203.png)

# Now Lets integrate the CI with CD

In the current setup the CD (ArgoCD) never takes the updated image form the CI. We need an image updated here.

So whenever CI part is done and the image is pushed to the registry the same image tag should be automatically updated in the helm values file. After that rest ArgoCD can its job.

```bash
#currently using the the older version of the image "v0.10.4"
kubectl describe po frontend-7dd5db5f5-xb7g8 -n boutique-app | grep "image"

Normal  Pulled     51m   kubelet            spec.containers{server}: Container image "ghcr.io/santhoshbr-30/microservices-demo/frontend:v0.10.4" already present on machine
```

## Install Argo Image Updater.

**Understand What ArgoCD Image Updater Actually Does**

It watches your container registry and when a new tag appears, it:

- updates the image tag inside Git
- commits the change
- ArgoCD syncs automatically

No kubectl. No manual deploy. Pure GitOps.

Docs:

- [https://artifacthub.io/packages/helm/argo/argocd-image-updater](https://artifacthub.io/packages/helm/argo/argocd-image-updater)
- [https://argocd-image-updater.readthedocs.io/en/stable/](https://argocd-image-updater.readthedocs.io/en/stable/)

Install in the cluster:

Add the repo

```bash
helm repo add argo https://argoproj.github.io/argo-helm
```

## Argo CD Image Updater: GHCR and Git write-back

The checked-in `ImageUpdater` configuration follows the newest `sha-<commit>` tag for each service and writes changes back to branch `main`.

Create a `kubernetes.io/dockerconfigjson` Secret named `ghcr-creds` in namespace `argocd` out of band if GHCR package access requires authentication. The repository references this Secret but contains no token or password.

Git write-back separately requires write access to this GitHub repository. Provide that access through Argo CD repository credentials; the GHCR pull Secret does not grant Git write permissions. Do not commit Git credentials.

Install the image updater with the checked-in values:

```bash
helm install argocd-image-updater argo/argocd-image-updater -f argocd/argo-image-updater-values-1.0.5.yaml -n argocd --version 1.0.5
```

Make sure its running:

```bash
kubectl get po -n argocd

NAME                                                        READY   STATUS    RESTARTS   AGE
argo-cd-argocd-application-controller-0                     1/1     Running   0          3h22m
argo-cd-argocd-applicationset-controller-769bdb7567-cxhtp   1/1     Running   0          23h
argo-cd-argocd-dex-server-86768bcd44-jtlf7                  1/1     Running   0          23h
argo-cd-argocd-notifications-controller-8b76b5d6f-wsflw     1/1     Running   0          23h
argo-cd-argocd-redis-5bfc9f9dc7-v76tt                       1/1     Running   0          23h
argo-cd-argocd-repo-server-6d684f8f65-z6vgx                 1/1     Running   0          175m
argo-cd-argocd-server-d5cb45b88-pcxfg                       1/1     Running   0          3h22m
argocd-image-updater-controller-684b4bd5f9-5w6xf            1/1     Running   0          34s
```

The `ImageUpdater` resource is maintained in `argocd/image-updater.yaml`. Apply it with:

```bash
kubectl apply -f argocd/image-updater.yaml
```

After the CI workflow publishes a `sha-<commit>` image, verify the ImageUpdater and Argo CD Application status. When synced, the Boutique site is available at `http://app.localtest.me`.

# Observability

We generally dont manage the observability stack by Argocd. Because anyone having access to Argocd can modify it.

## 1. Monitoring

Create a namespace:

```bash
kubectl create ns monitoring
```

## Setup Slack

go to [https://api.slack.com/apps](https://api.slack.com/apps)

If you have no slack accounts then this will ask you to setup that first.

Sign in with google

![image.png](docs/images/image%206.png)

Create a workspace

![image.png](docs/images/image%207.png)

![image.png](docs/images/image%208.png)

Create a dedicated channel where you want to receive the alerts.

**`#alertmanager`**

![image.png](docs/images/image%209.png)

Keep it public.

![image.png](docs/images/image%2010.png)

After this is done 

Go to [https://api.slack.com/apps](https://api.slack.com/apps) again.

![image.png](docs/images/image%2011.png)

From scartch

![image.png](docs/images/image%2012.png)

Give name and choose the workspace and create.

![image.png](docs/images/image%2013.png)

Head to **`Incoming Webhook`**

![image.png](docs/images/image%2014.png)

Turn it ON

![image.png](docs/images/image%2015.png)

Scroll down then Click on **`Add New Webhook`**

Select the channel and then allow.

![image.png](docs/images/image%2016.png)

Copy the Webhook and keep it somewhere pasted.

![image.png](docs/images/image%2017.png)

Don’t expose a **real Slack webhook URL** in your message.

Anyone can now send messages to your Slack channel.

You should:

- Store it in Kubernetes Secret instead of plain text in values.yaml
- Then mount the secret to that po.

### Create a Kubernetes Secret for Slack Webhook

On your cluster:

```bash
kubectl create secret generic alertmanager-slack-webhook \
  --from-literal=slack-webhook-url="<Webhook FQDN>" \
  -n monitoring
```

Verify:

```bash
kubectl get secret alertmanager-slack-webhook -n monitoring
```

### Kube-Prometheus-Stack

Add `kube-prometheus-stack`  repo:

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
```

get the helm values and save it in a file:

```bash
helm show values prometheus-community/kube-prometheus-stack --version 81.6.3 > observability/helm-values/kube-prom-stack-81.6.3.yaml 
```

Edit in `vi`

Attach the secret in `alertmanagerSpec:` section. So that it will mount to the pod.

```bash
alertmanager:
  alertmanagerSpec:
        secrets:
            - alertmanager-slack-webhook
```

Go to `alertmanger` section and find its `config` block:

```bash
config:
    global:
      resolve_timeout: 5m
    route:
      group_by: ['namespace']
      group_wait: 30s
      group_interval: 5m
      repeat_interval: 12h
      receiver: 'slack-notification'
      routes:
      - receiver: 'slack-notification'
        matchers:
          - severity = "critical"
    receivers:
    - name: 'slack-notification'
      slack_configs:
          - api_url_file: /etc/alertmanager/secrets/alertmanager-slack-webhook/slack-webhook-url
           channel: '#alerts'
           send_resolved: true
    templates:
    - '/etc/alertmanager/config/*.tmpl'
```

> [!TIP]
>
>Let’s break it down clearly 👇
>
>---
>
># 1. `global`
>
>```yaml
>global:resolve_timeout:5m
>```
>
>- If Alertmanager stops receiving an alert firing signal,
>- It waits **5 minutes**
>- Then marks the alert as **resolved**
>
>So alerts don’t instantly disappear if there’s a short scrape failure.
>
>---
>
># 2.  `route` (Main Routing Logic)
>
>This is the **core brain** of Alertmanager.
>
>```yaml
>route:group_by: ['namespace']group_wait:30sgroup_interval:5mrepeat_interval:12hreceiver:'slack-notification'
>```
>
>### ✅ `group_by: ['namespace']`
>
>Alerts are grouped by **Kubernetes namespace**.
>
>Meaning:
>
>- If 5 alerts fire in `production`
>- They get grouped into one Slack message (instead of 5 separate messages)
>
>---
>
>### ✅ `group_wait: 30s`
>
>Alertmanager waits **30 seconds** before sending the first notification.
>
>Why?
>
>To collect more alerts and group them.
>
>---
>
>### ✅ `group_interval: 5m`
>
>If new alerts join the same group,
>
>Alertmanager waits **5 minutes** before sending an updated notification.
>
>---
>
>### ✅ `repeat_interval: 12h`
>
>If an alert is still firing,
>
>It will resend the notification every **12 hours**.
>
>Prevents Slack spam.
>
>---
>
>### ✅ `receiver: 'slack-notification'`
>
>Default receiver = Slack
>
>If no sub-route matches → send to Slack.
>
>---
>
># 3. Sub-route (Severity Based)
>
>```yaml
>routes:-receiver:'slack-notification'matchers:-severity="critical"
>```
>
>This means:
>
>👉 If alert label contains:
>
>```
>severity="critical"
>```
>
>It goes to `slack-notification`.
>
>⚠️ In your case this is redundant because default receiver is already Slack.
>
>In real setups you might see:
>
>- Critical → PagerDuty
>- Warning → Slack
>- Info → Email
>
>---
>
># 4. Receivers (Where Alerts Go)
>
>```yaml
>receivers:-name:'slack-notification'slack_configs:
>```
>
>Defines the actual notification method.
>
>---
>
>### Slack Config
>
>```yaml
>api_url:'https://hooks.slack.com/services/...'channel:'#alerts'send_resolved:true
>```
>
>- `api_url` → Slack Webhook URL
>- `channel` → Slack channel to post in
>- `send_resolved: true` → Sends message when alert is fixed
>
>So Slack gets:
>
>🔥 Firing alert
>
>✅ Resolved alert
>
>---
>
># 5. Templates
>
>```yaml
>templates:-'/etc/alertmanager/config/*.tmpl'
>```
>
>This allows custom message formatting.
>
>You can define:
>
>- Custom Slack message layout
>- Add emojis
>- Show pod name, namespace, cluster name
>- Format nicely for production
>
>---
>

> [!TIP]
>**Prometheus alert rules set the severity label.**
>
>Alertmanager only reads it and routes based on it.
>
>Alertmanager does NOT decide what is critical.
>
>---
>
># How It Actually Works (End-to-End Flow)
>
>### 1. Application exposes metrics
>
>Example:
>
>```
>http_requests_total
>pod_memory_usage_bytes
>up
>```
>
>---
>
>### 2. Prometheus scrapes those metrics
>
>From:
>
>- Pods
>- Services
>- Nodes
>- Kubernetes API
>- etc.
>
>---
>
>### 3. Alert Rules Define When Something Is Critical
>
>Inside kube-prometheus-stack, there are many alert rules like:
>
>```yaml
>-alert:PodCrashLoopingexpr:kube_pod_container_status_restarts_total>5for:5mlabels:severity:criticalannotations:description:Podisrestartingfrequently
>```
>
>🚨 THIS is where `severity="critical"` is defined.
>
>Prometheus says:
>
>"If this condition is true → create an alert
>
>and attach label `severity=critical`"
>
>---
>
>### 4. Prometheus Sends Alert to Alertmanager
>
>When the condition becomes true:
>
>```json
>{"alertname":"PodCrashLooping","severity":"critical","namespace":"production"}
>```
>
>Prometheus pushes this to Alertmanager.
>
>---
>
>### 5. Alertmanager Routes Based on Labels
>
>Now your config says:
>
>```yaml
>matchers:-severity="critical"
>```
>
>So Alertmanager checks:
>
>IF severity == critical
>
>→ send to slack-notification
>
>---
>
># Example Real Scenario
>
>Imagine:
>
>```
>kube_node_status_condition{condition="Ready",status="true"} ==0
>```
>
>If a node goes NotReady → rule fires:
>
>```yaml
>labels:severity:critical
>```
>
>Alertmanager sees:
>
>```
>severity="critical"
>```
>
>Matches your route → sends to Slack 
>
>---
>
># So Who Decides Critical?
>
>Not:
>
>- App
>- Service
>- Kubernetes
>
>But:
>
>✔ Prometheus alert rule labels
>
>---
>
># In kube-prometheus-stack
>
>Most default rules already include severity labels like:
>
>- critical
>- warning
>- info
>
>You can check them:
>
>```bash
>kubectl get prometheusrules -n monitoring
>```
>
>Or:
>
>```bash
>kubectl describe prometheusrule <rule-name> -n monitoring
>```
>


Install:

```bash
helm upgrade -i kube-prometheus-stack prometheus-community/kube-prometheus-stack --version 81.6.3 -f helm-values/kube-prom-stack-81.6.3.yaml -n monitoring
```

Check if all the pods are running:

```bash
kubectl get po -n monitoring
```

Check the Services:

```bash
kubectl get svc -n monitoring
```

You should see the Alert Firing messages and Integration messege on slack.

![image.png](docs/images/image%2018.png)

You sill see both the resolved and firing alerts as we have set `resolved=true`

![image.png](docs/images/image%2019.png)

### Access monitoring services

The optional monitoring HTTPRoutes are in `observability/HTTProute-grafana.yaml` and `observability/HTTProute-prometheus.yaml`. They use the shared `main-gateway` and are available at `grafana.localtest.me` and `prometheus.localtest.me`; each route includes the expected Service name and port for verification.

## 2. Logging

- Elasticsearch stores logs, Filebeat ships them, and Kibana provides visualization.

The ECK values use k3s `local-path` storage. No cloud storage driver or cloud identity setup is required.

Create a namespace:

```bash
kubectl create ns logging
```

Install **`eck-operator`:**

Docs: [https://artifacthub.io/packages/helm/elastic/eck-operator](https://artifacthub.io/packages/helm/elastic/eck-operator)

```bash
helm repo add elastic https://helm.elastic.co
helm install eck-operator elastic/eck-operator --version 3.3.0 -n logging
```

Use the k3s default `local-path` StorageClass for Elastic data; do not install another StorageClass.

### Now Lets install the ECK- Components which the operator will manage:

Install **`eck-elasticsearch`:**

Docs: [https://artifacthub.io/packages/helm/elastic/eck-elasticsearch](https://artifacthub.io/packages/helm/elastic/eck-elasticsearch)

Run:

```bash
helm install eck-elasticsearch elastic/eck-elasticsearch --version 0.18.0 -n logging
```

The chart's default Elasticsearch resource is a single node with a 2Gi memory limit and a 1Gi PVC. ECK sizes the JVM heap to about half the container memory limit; the PVC uses the cluster's default `local-path` StorageClass.

Make sure its running:

```bash
kubectl get po -n logging

NAME                             READY   STATUS    RESTARTS   AGE
eck-elasticsearch-es-default-0   1/1     Running   0          3m14s
elastic-operator-0               1/1     Running   0          44m
```

You can check the CR as well:

```bash
kubectl get elasticsearch -n logging
```

```bash
kubectl  get pvc -n logging

NAME                                                STATUS   VOLUME                                     CAPACITY   ACCESS MODES   STORAGECLASS   VOLUMEATTRIBUTESCLASS   AGE
elasticsearch-data-eck-elasticsearch-es-default-0   Bound    <pvc-name>                                 1Gi        RWO            local-path     <unset>                 <age>

```

### Install **`eck-beat`** for shipping the log:

We will use Filebeat:

Docs: [https://artifacthub.io/packages/helm/elastic/eck-beats](https://artifacthub.io/packages/helm/elastic/eck-beats)

Run to get the values:

```bash
helm show values elastic/eck-beats --version 0.18.0 > observability/helm-values/eck-beats-0.18.0.yaml
```

Edit the file:

And add the following

Reference from this Doc: [https://www.elastic.co/docs/deploy-manage/deploy/cloud-on-k8s/configuration-beats#k8s-beat-chose-the-deployment-model](https://www.elastic.co/docs/deploy-manage/deploy/cloud-on-k8s/configuration-beats#k8s-beat-chose-the-deployment-model)

https://www.elastic.co/docs/deploy-manage/deploy/cloud-on-k8s/configuration-examples-beats

vi **`observability/helm-values/eck-beats-0.18.0.yaml`**

```bash
---

version: 9.3.0

labels: {}

annotations: {}

type: filebeat

elasticsearchRef:
  name: eck-elasticsearch
  namespace: logging

daemonSet:
  podTemplate:
    spec:
      serviceAccount: elastic-beat-filebeat
      automountServiceAccountToken: true
      terminationGracePeriodSeconds: 30
      dnsPolicy: ClusterFirstWithHostNet
      hostNetwork: true
      containers:
        - name: filebeat
          securityContext:
            runAsUser: 0
          env:
          - name: NODE_NAME
            valueFrom:
              fieldRef:
                fieldPath: spec.nodeName
          volumeMounts:
          - mountPath: /var/log/containers
            name: varlogcontainers
          - mountPath: /var/log/pods
            name: varlogpods
          - mountPath: /var/lib/docker/containers
            name: varlibdockercontainers  
      volumes:
        - name: varlogcontainers
          hostPath:
            path: /var/log/containers
            type: Directory
        - name: varlogpods
          hostPath:
            path: /var/log/pods
            type: Directory
        - name: varlibdockercontainers
          hostPath:
            path: /var/lib/docker/containers

config:
  filebeat:
      autodiscover:
        providers:
        - node: ${NODE_NAME}
          type: kubernetes
          hints:
            enabled: true
            default_config:
              type: filestream
              id: kubernetes-container-logs-${data.kubernetes.pod.name}-${data.kubernetes.container.id}
              paths:
              - /var/log/containers/*${data.kubernetes.container.id}.log
              parsers:
              - container: {}
              prospector:
                scanner:
                  fingerprint.enabled: true
                  symlinks: true
              file_identity.fingerprint: {}
  processors:
   - add_host_metadata: {}

secureSettings: []

serviceAccount:
  name: elastic-beat-filebeat
  namespace: logging

clusterRoleBinding:
  name: elastic-beat-autodiscover-binding
  subjects:
  - kind: ServiceAccount
    name: elastic-beat-filebeat
    namespace: logging
  roleRef:
    kind: ClusterRole
    name: elastic-beat-autodiscover
    apiGroup: rbac.authorization.k8s.io

clusterRole:
  name: elastic-beat-autodiscover
  rules:
  - apiGroups: [""]
    resources:
    - events
    - pods
    - namespaces
    - nodes
    verbs:
    - get
    - watch
    - list
  - apiGroups: ["apps"]
    resources:
    - replicasets
    verbs:
    - get
    - list
    - watch
  - apiGroups: ["batch"]
    resources:
    - jobs
    verbs:
    - get
    - list
    - watch
```

Make sure your values matche to the above config.



> [!NOTE]
>
>The reference should match to the elasticsearch CR name.
>
>```bash
>elasticsearchRef:
>  name: eck-elasticsearch
>```


Install:

```bash
helm upgrade -i eck-beats elastic/eck-beats --version 0.18.0 -f helm-values/eck-beats-0.18.0.yaml -n logging
```

Run:

```bash
kubectl get po -n logging

NAME                             READY   STATUS    RESTARTS   AGE
eck-beats-beat-filebeat-lfxcn    1/1     Running   0          3m19s
eck-beats-beat-filebeat-nr2nq    1/1     Running   0          3m19s
eck-beats-beat-filebeat-xbtgn    1/1     Running   0          3m19s
eck-elasticsearch-es-default-0   1/1     Running   0          57m
elastic-operator-0               1/1     Running   0          98m

```

Check the CR:

```bash
kubectl get beats -n logging

NAME        HEALTH   AVAILABLE   EXPECTED   TYPE       VERSION   AGE
eck-beats   green    3           3          filebeat   9.3.0     24m

```

Installing **`eck-Kibana`:**

Get the values:

```bash
helm show values elastic/eck-kibana --version 0.18.0 > observability/helm-values/eck-kibana-0.18.0.yaml
```

Edit:

vi **`observability/helm-values/eck-kibana-0.18.0.yaml`**

```bash
elasticsearchRef:
  name: eck-elasticsearch
  namespace: logging

```

Install:

```bash
helm install eck-kibana elastic/eck-kibana --version 0.18.0 -f observability/helm-values/eck-kibana-0.18.0.yaml -n logging
```

It takes some time to run the pod and the CR, After 2-3 minutes check 

```bash
kubectl get kibana -n logging

NAME         HEALTH   NODES   VERSION   AGE
eck-kibana   green    1       9.3.0     3m10s
```

Check pods:

```bash
kubectl get po  -n logging

NAME                             READY   STATUS    RESTARTS   AGE
eck-beats-beat-filebeat-lfxcn    1/1     Running   0          7h24m
eck-beats-beat-filebeat-nr2nq    1/1     Running   0          7h24m
eck-beats-beat-filebeat-xbtgn    1/1     Running   0          7h24m
eck-elasticsearch-es-default-0   1/1     Running   0          8h
eck-kibana-kb-649c97899-2xn6p    1/1     Running   0          2m52s
elastic-operator-0               1/1     Running   0          8h
```

The existing HTTPRoute sends `kibana.localtest.me` through the shared `main-gateway` to the ECK Kibana service. Apply it with:

```bash
kubectl apply -f observability/HTTProute-kibana.yaml
```

Verify:

```bash
kubectl get httproute -n logging
NAME           HOSTNAMES               AGE
kibana-route   ["kibana.localtest.me"]   <age>
```

Head to the browser and access the Kibana UI at `http://kibana.localtest.me`.

![image.png](docs/images/image%2028.png)

The defaukt user is  **`elastic` .** Get you password from the below command

```bash
kubectl get secret eck-elasticsearch-es-elastic-user -n logging -o go-template='{{.data.elastic | base64decode}}'
```

Go to discover section:

![image.png](docs/images/image%2029.png)

In search field section search for “`namespace`” and the select `kubernetes.namespace`

Click on that and select your app namepsace 

![image.png](docs/images/image%2030.png)

Click on the plus icon to view the logs from the namespace

![image.png](docs/images/image%2031.png)

See the logs:

![image.png](docs/images/image%2032.png)

Expand it to see the full logs i json or table format:

![image.png](docs/images/image%2033.png)

Similarly you can check any pod’s logs by adding the right field, You can even filter to by adding multiple labels.

For example i can see the logs for `frontend` app, by adding the field `app`

![image.png](docs/images/image%2034.png)

![image.png](docs/images/image%2035.png)

Now i can only see `frontend` pod’s log in the `boutique-app` namespace

# Scaling & Reliability

We are using the microservices demo (Online Boutique style architecture), and we have a **`loadgenerator`** service.

Goal:

1. Use loadgenerator to generate traffic
2. Enable Horizontal Pod Autoscaler (HPA)
3. Observe scaling behavior
4. Validate reliability

Let’s do this properly, step by step.

---

### What Is Load Generator?

In the Online Boutique demo, `loadgenerator` continuously sends HTTP traffic to the `frontend` service.

So traffic flow:

```
loadgenerator → frontend → other services
```

Scaling will usually be applied to:

- frontend
- cartservice
- checkoutservice
- recommendationservice

---

### STEP 1 — Install metric server using helm

HPA requires metrics from Kubernetes

Docs: [https://artifacthub.io/packages/helm/metrics-server/metrics-server](https://artifacthub.io/packages/helm/metrics-server/metrics-server)

Run:

```bash
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
```

Install:

```bash
helm install metrics-server metrics-server/metrics-server --version 3.13.0 -n kube-system
```

Check if the pods are running:

```bash
kubectl get po -n kube-system | grep "metrics-server"
```

Confirm that metric server is working by running:

```bash
kubectl top nodes

NAME                         CPU(cores)   CPU(%)   MEMORY(bytes)   MEMORY(%)   
ip-10-0-1-64.ec2.internal    90m          4%       2150Mi          68%         
ip-10-0-2-253.ec2.internal   44m          2%       2576Mi          82%         
ip-10-0-3-56.ec2.internal    116m         6%       2322Mi          73% 

kubectl top pods -n boutique-app

NAME                                     CPU(cores)   MEMORY(bytes)   
adservice-68f9bcd546-qt5pw               2m           101Mi           
cartservice-6b848f4d6b-86gns             3m           71Mi            
checkoutservice-d76f9996b-7fzzt          1m           10Mi            
currencyservice-5d47fbbcbd-q4fsl         5m           37Mi            
emailservice-fffd8bb8c-jfnsq             2m           39Mi            
frontend-57c5fdc47c-v2hls                8m           14Mi            
loadgenerator-7f56fdb774-bcl4s           3m           76Mi            
paymentservice-75c7596665-jnz8h          1m           126Mi           
productcatalogservice-78f985f9cd-fg2ls   4m           9Mi             
recommendationservice-6685dcbd7d-xwlsz   4m           41Mi            
redis-cart-8649b96fbb-vw2bw              2m           6Mi             
shippingservice-586996844-jncl4          1m           9Mi
```

### STEP 2 — Verify Resource Requests Are Set

HPA needs CPU requests defined.

Check one service:

```bash
kubectl get deploy frontend -n boutique-app -o yaml | grep -A10 resources
```

output:

```bash
 resources:
          limits:
            cpu: 200m
            memory: 128Mi
          requests:
            cpu: 100m
            memory: 64Mi
```

### STEP 3 — Create HPA for Frontend

Start simple.

Create `scaling/frontend-hpa.yaml`:

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: frontend-hpa
  namespace: boutique-app
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: frontend
  minReplicas: 1
  maxReplicas: 6
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 5
```

Intentionally kept the `averageUtilization` to 5. Explained in the later steps.

Apply:

```bash
kubectl apply -f frontend-hpa.yaml
```

Check:

```bash
kubectl get hpa -n boutique-app
```

### STEP 4 — Increase Load (Not required in our case)

> [!NOTE]
>
> **If you have deployed through manifests or statiscally deployed the app then this is applicable**

Your loadgenerator is already running:

```
loadgenerator-7f56fdb774-bcl4s
```

To increase load:

Edit the deployment:

```bash
kubectl edit deploy loadgenerator -n boutique-app
```

Find environment variable:

```
USERS
```

Increase it:

```yaml
-name:USERS value:"200"
```

Save.

This increases concurrent simulated users.

**in our case this WILL be overwritten.**

**Because:**

- **Our application is deployed via Helm**
- **It is managed by Argo CD**
- **ArgoCD continuously reconciles cluster state to match Git**

**So if you do:**

```bash
kubectl edit deploy loadgenerator -n boutique-app
```

**ArgoCD will detect drift and revert it back to the Helm-defined value.**

**That’s expected behavior in GitOps.**

---

### What You Should Do Instead (Correct Way)

We must modify the value in Git — not in the cluster.

> [!IMPORTANT]
>
>
>## HPA Configuration in a GitOps-Managed Environment
>
>Since the application is managed using GitOps (via Argo CD), all configuration changes must follow the Git workflow.
>
>- If the HPA configuration is defined in the Helm values file → ✅ This is the correct approach.
>- If changes are made directly in the cluster using `kubectl edit` → ❌ Argo CD will automatically revert them to match the Git repository.
>
>### Correct Process
>
>1. Update the HPA configuration in the Helm values file.
>2. Commit and push the changes to the Git repository.
>3. Allow Argo CD to sync and apply the updated configuration to the cluster.
>
>---
>
>## Testing HPA Behavior
>
>For testing purposes, the `averageUtilization` was reduced from 50% to 5%.
>
>Setting such a low value ensures:
>
>- Even minimal CPU usage will exceed the threshold.
>- HPA will trigger scaling quickly.
>- It becomes easy to verify that autoscaling is functioning correctly.
>
>This configuration is **only for testing and demonstration purposes**.
>
>In a real production environment:
>
>- CPU thresholds would be carefully tuned.
>- Scaling decisions would be based on realistic load patterns.
>- Extremely low utilization targets like 5% would not be used.
>
>The goal here is simply to validate that the HPA mechanism is working as expected.
>


### STEP 5 — Watch Scaling

Open two terminals.

Terminal 1:

```bash
kubectl get hpa -n boutique-app -w
```

You should see:

```bash
NAME           REFERENCE             TARGETS      MINPODS   MAXPODS   REPLICAS   AGE
frontend-hpa   Deployment/frontend   cpu: 9%/5%   1         6         1          3m1s
frontend-hpa   Deployment/frontend   cpu: 8%/5%   1         6         2          3m15s
frontend-hpa   Deployment/frontend   cpu: 10%/5%   1         6         2          3m30s
frontend-hpa   Deployment/frontend   cpu: 5%/5%    1         6         2          3m45s
frontend-hpa   Deployment/frontend   cpu: 4%/5%    1         6         2          4m
frontend-hpa   Deployment/frontend   cpu: 5%/5%    1         6         2          4m15s

```

Terminal 2:

```bash
kubectl get pods -n boutique-app -w
```

You should see:

```
frontend-57c5fdc47c-v2hls                1/1     Running   0               23h
frontend-57c5fdc47c-zhmk4                1/1     Running   0               4m50s
```

Scaling up automatically.

---

### Validate CPU Trigger

Run:

```bash
kubectl top pods -n boutique-app
```

If CPU crosses 5% of the requests, replicas increase.

### Observe in Kibana

In Kibana:

Filter:

```
kubernetes.deployment.name: "frontend"
```

You’ll see more pods appearing.

You can even create a visualization showing replica count over time.

---

### STEP 6 — Add HPA for Other Services

You should also scale:

- cartservice
- checkoutservice
- recommendationservice

Same HPA structure, just change `name`.

![image.png](docs/images/image%2036.png)

![image.png](docs/images/image%203.png)

![image.png](docs/images/image%2037.png)

---

---

>## 🎉 Congratulations!
>
>If you’ve made it this far and successfully deployed the application — well done!
>
>You’ve just completed a full hands-on implementation. Keep going and keep building 🚀

---

---

# CleanUp
Remove locally managed workloads through Argo CD or by deleting only the specific manifests you applied. The shared Gateway and cluster components are managed outside this application.
---
---
---
---
# FAQs
## How to push the images to GHCR (Github Container Registry) ?
<details>

<summary>Click to get Answer</summary>

Create a PAT clasic token with the below permission.

Give permissions:

```
Packages → Read&Write
```

If private repo add the below as well:

```
Contents → Read
```

## Docker Login

Useful if you store images there.

```bash
echo <TOKEN> | docker login ghcr.io \
   -u USERNAME \
   --password-stdin
```

Tag/Retag your image:

```bash
docker tag ghcr.io/santhoshbr-30/microservices-demo/adservice:v0.10.4 ghcr.io/santhoshbr-30/microservices-demo/adservice:v0.10.4
```

Push the image:

```bash
  docker push ghcr.io/santhoshbr-30/microservices-demo/adservice:v0.10.4
```
</details>


## How to create the helm package and store it in the GHCR ?

<details>

<summary>Click to get Answer</summary>

### Step 1 - Create Token
Create a PAT clasic token with the below permission.

Give permissions:

```
Packages → Read&Write
```

If private repo add the below as well:

```
Contents →Read
```

### Step 2 — Login via Helm

Run:

```bash
echo <YOUR_TOKEN> | helm registry login ghcr.io \
   -u YOUR_GITHUB_USERNAME \
   --password-stdin
```

If successful:

```
Login Succeeded
```

Done.

### Docker Login Too (Optional)

Useful if you store images there.

```bash
echo <TOKEN> | docker login ghcr.io \
   -u USERNAME \
   --password-stdin
```

## What Your Chart Path Will Look Like

OCI format:

```
oci://ghcr.io/<OWNER>/charts/onlineboutique
```

Example:

```
oci://ghcr.io/santhoshbr-30/charts/onlineboutique
```

Do :

```bash
helm package .
```

You will see the package will get created with `.tgz`  format

```bash
ubuntu@ip-10-0-101-164:~/gitops-microservices-k3s/helm-chart$ ls
Chart.yaml  README.md  onlineboutique-0.10.4.tgz  templates  values.yaml
```

Push to the repository:

```bash
helm push onlineboutique-0.10.4.tgz oci://ghcr.io/santhoshbr-30
```

Now you can directly install the package using the below command

(Make sure its public)

```bash
helm install boutique oci://ghcr.io/santhoshbr-30/onlineboutique --version 0.10.4
```
</details>

---
---
                                        End
---
---
