# Modern DevOps/DevSecOps Architecture

## Overview
This document outlines the modernized CI/CD pipeline architecture implementing GitOps, shift-left security, policy-as-code, and progressive deployment strategies.

## Architecture Components

### 1. GitOps Workflow (Argo CD)

**Single Source of Truth**: All deployment configurations are stored in Git repositories.

**Automated Reconciliation**: Argo CD continuously monitors Git repositories and synchronizes cluster state.

**Environment Promotion**:
- Development: Auto-sync enabled with immediate deployment
- Staging: Auto-sync with validation gates
- Production: Manual approval required for deployment

**Benefits**:
- Declarative infrastructure and application deployment
- Automatic drift correction
- Audit trail via Git history
- Easy rollback with `git revert`

### 2. Shift-Left Security

#### Pre-Build Phase
1. **Secret Scanning** (Gitleaks)
   - Prevents credentials from being committed
   - Runs on every PR and push

2. **SAST - Static Application Security Testing** (Bandit)
   - Python code security vulnerabilities
   - Integrated into CI pipeline

3. **Dependency Scanning** (Safety, Snyk)
   - Identifies vulnerable dependencies
   - Automated security updates

4. **SonarQube Analysis**
   - Code quality metrics
   - Security hotspots
   - Technical debt tracking

#### Build Phase
1. **SBOM Generation** (Syft)
   - Software Bill of Materials
   - Tracks all dependencies
   - Compliance requirement

2. **Container Scanning** (Trivy)
   - Vulnerability scanning of container images
   - Critical CVE detection
   - Automatic pipeline failure on critical issues

#### Post-Build Phase
1. **Policy Validation** (OPA/Conftest)
   - Infrastructure compliance checks
   - Kubernetes manifest validation
   - Dockerfile best practices

### 3. Policy-as-Code (OPA)

**Kubernetes Policies**:
- Containers must not run as root
- Read-only root filesystems required
- Resource limits mandatory
- Liveness/readiness probes required
- No privileged containers
- Approved registries only
- No :latest tags

**Terraform Policies**:
- No public S3 buckets
- EKS clusters must be private
- EBS volumes must be encrypted
- RDS backup retention >= 7 days
- Security groups must restrict access
- ECR repositories must scan on push

**Dockerfile Policies**:
- Base images must specify tags
- No :latest tags
- No secrets in ENV variables
- USER instruction required
- HEALTHCHECK recommended

### 4. Progressive Deployment Strategies

#### Canary Deployments (Flagger)
- Gradual traffic shift (5% → 10% → 25% → 50% → 100%)
- Automated metrics analysis
- Automatic rollback on failures
- Prometheus integration for metrics

**Canary Configuration**:
```yaml
- Initial traffic: 5%
- Step increment: 10%
- Max weight: 50%
- Interval: 30s
- Success rate threshold: 99%
- Request duration P99: <500ms
```

#### Blue/Green Deployments
- Two identical environments (Blue/Green)
- Instant traffic switching
- Zero-downtime deployments
- Quick rollback capability

**Deployment Process**:
1. Deploy new version to inactive environment
2. Run health checks and validation
3. Switch traffic via service selector
4. Keep old version running for quick rollback

### 5. Immutable Artifact Workflow

**Build Once, Deploy Everywhere**:
1. Application built once in CI pipeline
2. Docker image tagged with commit SHA
3. Image pushed to ECR registry
4. Same image promoted through environments:
   - Dev: `app:dev-abc123`
   - Staging: `app:staging-abc123`
   - Production: `app:prod-abc123`

**Benefits**:
- Consistent deployments across environments
- No "works in dev, fails in prod" issues
- Faster deployments (no rebuilding)
- Better traceability

### 6. Environment Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     GitHub Repository                        │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │   App Code   │  │   Terraform  │  │    GitOps    │      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
└─────────────────────────────────────────────────────────────┘
           │                  │                   │
           ▼                  ▼                   ▼
┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐
│   GitHub        │  │   GitHub        │  │   Argo CD       │
│   Actions       │  │   Actions       │  │   Operator      │
│   (CI/CD)       │  │   (Terraform)   │  │   (GitOps)      │
└─────────────────┘  └─────────────────┘  └─────────────────┘
           │                  │                   │
           ▼                  ▼                   ▼
┌─────────────────────────────────────────────────────────────┐
│                         AWS Account                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │     ECR      │  │     EKS      │  │     VPC      │      │
│  │  (Registry)  │  │  (Cluster)   │  │  (Network)   │      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                   EKS Cluster Components                     │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │   Argo CD    │  │   Flagger    │  │  Gatekeeper  │      │
│  │   (GitOps)   │  │  (Canary)    │  │  (OPA/Policy)│      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │  Prometheus  │  │   Grafana    │  │   Falco      │      │
│  │  (Metrics)   │  │  (Dashboards)│  │  (Runtime)   │      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
└─────────────────────────────────────────────────────────────┘
```

## Pipeline Flow

### Application Pipeline (weatherappPYTHON-INADEV)

```
Developer Push → GitHub
       ↓
1. Shift-Left Security Checks
   ├─ Secret Scanning (Gitleaks)
   ├─ SAST (Bandit)
   ├─ Dependency Scan (Safety)
   └─ SonarQube Analysis
       ↓
2. Build & Test
   ├─ Unit Tests
   ├─ Docker Build
   ├─ Push to ECR
   └─ Generate SBOM
       ↓
3. Container Security
   ├─ Trivy Scan
   └─ Fail on Critical CVEs
       ↓
4. Policy Validation
   ├─ OPA/Conftest
   ├─ Kubernetes Manifests
   └─ Dockerfile Policies
       ↓
5. Update GitOps Repo
   ├─ Update image tag
   └─ Commit to GitOps repo
       ↓
6. Argo CD Sync
   ├─ Dev (auto-sync)
   ├─ Staging (auto-sync)
   └─ Production (manual approval)
       ↓
7. Progressive Deployment
   ├─ Canary Rollout (Flagger)
   ├─ Metrics Analysis
   └─ Auto Rollback if needed
```

### Infrastructure Pipeline (eks-terraform-deploy-INADEV)

```
Terraform Changes → GitHub
       ↓
1. Pre-Deployment Checks
   ├─ Terraform Format
   ├─ TFLint
   ├─ Checkov (Security)
   ├─ TFSec (Static Analysis)
   └─ Infracost (Cost Estimation)
       ↓
2. Terraform Plan
   ├─ terraform init
   ├─ terraform validate
   └─ terraform plan
       ↓
3. Policy Validation
   └─ OPA Policy Check on Plan
       ↓
4. Manual Approval Gate
   └─ Production Environment
       ↓
5. Terraform Apply
   ├─ terraform apply
   ├─ Update kubeconfig
   └─ Install Helm
       ↓
6. Post-Deployment Validation
   ├─ Verify EKS Cluster
   └─ Notifications (Slack)
```

## Key Improvements Over Classic Pipeline

| Aspect | Classic Pipeline | Modern Pipeline |
|--------|-----------------|-----------------|
| **Trigger** | Every push | Event-driven |
| **Deployment** | Direct to K8s | GitOps + Progressive |
| **Rollback** | Manual scripts | Automatic via Git/Traffic shift |
| **Security** | Post-build scanning | Shift-left + continuous validation |
| **Artifacts** | Rebuild per environment | Immutable promotion |
| **Drift** | Manual detection | Automatic reconciliation |
| **Policy** | Manual reviews | Automated policy gates |
| **Cost** | Unknown until deploy | Pre-deployment cost estimation |

## Security Layers

### Layer 1: Development Time
- IDE security plugins
- Pre-commit hooks
- Secret scanning

### Layer 2: Pre-Build
- Code scanning (SAST)
- Dependency analysis
- Quality gates (SonarQube)

### Layer 3: Build Time
- Secure base images
- Multi-stage builds
- SBOM generation

### Layer 4: Post-Build
- Container image scanning
- Vulnerability assessment
- Policy validation

### Layer 5: Pre-Deployment
- Manifest validation
- Infrastructure policy checks
- Cost analysis

### Layer 6: Runtime
- Network policies
- Pod security policies
- Runtime threat detection (Falco)
- OPA Gatekeeper admission control

## Monitoring and Observability

### Metrics
- Prometheus for metrics collection
- Grafana for visualization
- Custom application metrics
- Deployment success rates

### Logging
- Centralized logging (CloudWatch)
- Application logs
- Audit logs
- Security event logs

### Tracing
- Distributed tracing
- Request flow analysis
- Performance bottlenecks

## Implementation Checklist

### Phase 1: Security Foundation
- [x] Implement shift-left security scanning
- [x] Add secret scanning (Gitleaks)
- [x] Configure SAST tools (Bandit)
- [x] Set up dependency scanning
- [x] Integrate SonarQube

### Phase 2: Policy-as-Code
- [x] Define OPA policies for Kubernetes
- [x] Create Terraform security policies
- [x] Implement Dockerfile policies
- [x] Configure policy enforcement gates

### Phase 3: GitOps
- [x] Set up Argo CD
- [x] Create Kustomize overlays for environments
- [x] Configure auto-sync for dev/staging
- [x] Set manual approval for production

### Phase 4: Progressive Delivery
- [x] Install Flagger
- [x] Configure canary deployments
- [x] Set up blue/green deployment
- [x] Create metrics-based rollback rules

### Phase 5: Immutable Artifacts
- [x] Implement build-once strategy
- [x] Tag images with commit SHA
- [x] Set up image promotion workflow
- [x] Generate and track SBOMs

## Quick Start

### 1. Setup Infrastructure
```bash
cd eks-terraform-deploy-INADEV
terraform init
terraform plan
terraform apply
```

### 2. Install Argo CD
```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl apply -f argocd/applications.yaml
```

### 3. Install Flagger
```bash
kubectl apply -k github.com/fluxcd/flagger//kustomize/linkerd
kubectl apply -f progressive-delivery/flagger-setup.yaml
```

### 4. Deploy Application
```bash
# GitOps will auto-deploy to dev/staging
# For production, approve in Argo CD UI

# Or manually:
kubectl apply -k gitops/overlays/production
```

### 5. Blue/Green Deployment
```bash
cd progressive-delivery
./switch-traffic.sh
```

## Rollback Procedures

### GitOps Rollback
```bash
git revert <commit-hash>
git push
# Argo CD will auto-sync and revert
```

### Blue/Green Rollback
```bash
kubectl patch svc weatherapp-active -n weatherapp-prod \
  -p '{"spec":{"selector":{"version":"blue"}}}'
```

### Canary Rollback
Automatic rollback if:
- Success rate < 99%
- P99 latency > 500ms
- Health checks fail

## Security Incident Response

### 1. Critical CVE Detected
```bash
# Stop deployments
kubectl scale deployment weatherapp --replicas=0

# Review CVE details
trivy image <image-name>

# Build patched image
docker build -t weatherapp:patched .

# Update GitOps repo with new image
# Deploy via canary to validate
```

### 2. Policy Violation
```bash
# Review policy violation
conftest test manifest.yaml -p policies/

# Fix violation
# Re-run validation
# Commit fix
```

## Best Practices

1. **Never bypass security scans** - All code must pass security gates
2. **Immutable infrastructure** - Never modify running containers
3. **Git as single source of truth** - All changes via Git commits
4. **Automated rollbacks** - Don't rely on manual intervention
5. **Progressive rollouts** - Start small, validate, then scale
6. **Policy enforcement** - Automate compliance checks
7. **Monitor everything** - Metrics, logs, traces
8. **Regular updates** - Keep dependencies and tools current

## Troubleshooting

### Argo CD Not Syncing
```bash
# Check application status
kubectl get applications -n argocd

# View sync status
argocd app get weatherapp-dev

# Force sync
argocd app sync weatherapp-dev
```

### Flagger Canary Stuck
```bash
# Check canary status
kubectl get canary -n weatherapp

# View events
kubectl describe canary weatherapp -n weatherapp

# Check metrics
kubectl logs -n flagger-system deployment/flagger
```

### Policy Violation
```bash
# Test policies locally
conftest test deployment.yaml -p policies/

# Check OPA logs
kubectl logs -n gatekeeper-system -l app=gatekeeper
```

## Future Enhancements

1. **Service Mesh Integration** (Istio/Linkerd)
   - Advanced traffic management
   - mTLS between services
   - Enhanced observability

2. **Chaos Engineering** (Chaos Mesh)
   - Resilience testing
   - Failure injection
   - Recovery validation

3. **Advanced Monitoring** (Datadog/New Relic)
   - APM integration
   - Business metrics
   - User experience monitoring

4. **Feature Flags** (LaunchDarkly)
   - Progressive feature rollout
   - A/B testing
   - Emergency kill switches

5. **DORA Metrics Dashboard**
   - Deployment frequency
   - Lead time for changes
   - Time to restore service
   - Change failure rate

## Conclusion

This modernized pipeline provides:
- **Security**: Multiple layers of automated security scanning
- **Speed**: Faster deployments with progressive delivery
- **Safety**: Automated rollbacks and policy enforcement
- **Simplicity**: GitOps-based declarative deployments
- **Observability**: Comprehensive monitoring and tracing
- **Compliance**: Policy-as-code and audit trails

The architecture is production-ready and follows industry best practices for modern DevOps/DevSecOps.
