# Implementation Guide: Modern DevOps/DevSecOps Pipeline

## Prerequisites

### Required Tools
- AWS CLI configured with appropriate credentials
- kubectl (v1.28+)
- Terraform (v1.6+)
- Helm (v3.12+)
- Git
- Docker

### Required Secrets

Create the following secrets in your GitHub repository:

```bash
# AWS Credentials
AWS_ACCESS_KEY_ID
AWS_SECRET_ACCESS_KEY
AWS_ACCOUNT_ID

# Security Tools
SONAR_TOKEN
SONAR_HOST_URL
INFRACOST_API_KEY
GITLEAKS_LICENSE (optional)

# GitOps
GITOPS_PAT  # Personal Access Token for GitOps repo

# Notifications
SLACK_WEBHOOK
```

## Step-by-Step Implementation

### Step 1: Infrastructure Setup (eks-terraform-deploy-INADEV)

1. **Initialize Terraform Backend**
```bash
cd eks-terraform-deploy-INADEV

# Review and update backend configuration
vi backend.tf

# Initialize
terraform init
```

2. **Review Security Policies**
```bash
# Install Conftest
brew install conftest  # macOS
# or
wget https://github.com/open-policy-agent/conftest/releases/download/v0.49.1/conftest_0.49.1_Linux_x86_64.tar.gz

# Test policies
conftest test main.tf -p policies/
```

3. **Deploy Infrastructure**
```bash
# Plan
terraform plan -out=tfplan

# Review the plan
terraform show tfplan

# Apply
terraform apply tfplan
```

4. **Configure kubectl**
```bash
# Update kubeconfig for EKS
aws eks update-kubeconfig --name betech-cluster --region us-west-2

# Verify
kubectl get nodes
```

### Step 2: Install GitOps Components

1. **Install Argo CD**
```bash
# Create namespace
kubectl create namespace argocd

# Install Argo CD
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Wait for pods to be ready
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=argocd-server -n argocd --timeout=300s

# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d

# Port forward to access UI
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Login (in another terminal)
argocd login localhost:8080 --username admin --password <password-from-above>
```

2. **Configure Argo CD Applications**
```bash
cd weatherappPYTHON-INADEV

# Apply application definitions
kubectl apply -f argocd/applications.yaml

# Apply configuration
kubectl apply -f argocd/argocd-config.yaml
```

### Step 3: Install Progressive Delivery Tools

1. **Install Flagger**
```bash
# Add Flagger Helm repo
helm repo add flagger https://flagger.app

# Install Flagger
kubectl apply -f https://raw.githubusercontent.com/fluxcd/flagger/main/artifacts/flagger/crd.yaml

helm upgrade -i flagger flagger/flagger \
  --namespace flagger-system \
  --create-namespace \
  --set meshProvider=kubernetes \
  --set metricsServer=http://prometheus.monitoring:9090

# Verify installation
kubectl get pods -n flagger-system
```

2. **Install Prometheus (for Flagger metrics)**
```bash
# Add Prometheus Helm repo
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Install Prometheus
helm install prometheus prometheus-community/prometheus \
  --namespace monitoring \
  --create-namespace \
  --set alertmanager.enabled=false \
  --set pushgateway.enabled=false

# Verify
kubectl get pods -n monitoring
```

### Step 4: Install Policy Enforcement

1. **Install OPA Gatekeeper**
```bash
# Install Gatekeeper
kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/master/deploy/gatekeeper.yaml

# Wait for pods
kubectl wait --for=condition=ready pod -l control-plane=controller-manager -n gatekeeper-system --timeout=300s

# Verify
kubectl get pods -n gatekeeper-system
```

2. **Apply Constraint Templates**
```bash
# Create constraint templates from OPA policies
kubectl apply -f - <<EOF
apiVersion: templates.gatekeeper.sh/v1beta1
kind: ConstraintTemplate
metadata:
  name: k8srequiredlabels
spec:
  crd:
    spec:
      names:
        kind: K8sRequiredLabels
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8srequiredlabels
        violation[{"msg": msg}] {
          provided := {label | input.review.object.metadata.labels[label]}
          required := {label | label := input.parameters.labels[_]}
          missing := required - provided
          count(missing) > 0
          msg := sprintf("Missing required labels: %v", [missing])
        }
EOF
```

### Step 5: Setup CI/CD Pipelines

1. **Configure GitHub Actions for Weather App**
```bash
cd weatherappPYTHON-INADEV

# The .github/workflows/ci-pipeline.yml is already created
# Ensure all required secrets are set in GitHub repository settings

# Test the workflow locally (optional)
# Install act: brew install act
act -l  # List workflows
```

2. **Configure GitHub Actions for Terraform**
```bash
cd eks-terraform-deploy-INADEV

# The .github/workflows/terraform-pipeline.yml is already created
# Review and commit
git add .github/workflows/terraform-pipeline.yml
git commit -m "Add modern Terraform pipeline"
git push
```

### Step 6: Deploy Application

1. **Build and Push Initial Image**
```bash
cd weatherappPYTHON-INADEV

# Build using secure Dockerfile
docker build -f Dockerfile.secure -t weatherapp:v1.5.2 .

# Tag for ECR
AWS_ACCOUNT_ID=374965156099  # Replace with your account ID
docker tag weatherapp:v1.5.2 $AWS_ACCOUNT_ID.dkr.ecr.us-west-2.amazonaws.com/weatherapp:v1.5.2

# Login to ECR
aws ecr get-login-password --region us-west-2 | docker login --username AWS --password-stdin $AWS_ACCOUNT_ID.dkr.ecr.us-west-2.amazonaws.com

# Push
docker push $AWS_ACCOUNT_ID.dkr.ecr.us-west-2.amazonaws.com/weatherapp:v1.5.2
```

2. **Deploy via Kustomize**
```bash
# Deploy to dev
kubectl apply -k gitops/overlays/dev

# Verify deployment
kubectl get pods -n weatherapp-dev

# Deploy to staging
kubectl apply -k gitops/overlays/staging

# For production, use Argo CD UI or:
argocd app sync weatherapp-production
```

### Step 7: Test Progressive Deployment

1. **Test Canary Deployment**
```bash
# Apply canary configuration
kubectl apply -f gitops/base/canary.yaml -n weatherapp-dev

# Watch canary progress
kubectl get canary weatherapp -n weatherapp-dev -w

# Check Flagger events
kubectl describe canary weatherapp -n weatherapp-dev
```

2. **Test Blue/Green Deployment**
```bash
# Apply blue/green deployments
kubectl apply -f progressive-delivery/blue-green-deployment.yaml

# Switch traffic
cd progressive-delivery
./switch-traffic.sh

# Verify
kubectl get svc weatherapp-active -n weatherapp-prod -o yaml
```

### Step 8: Validate Security Scanning

1. **Test Policy Validation**
```bash
cd weatherappPYTHON-INADEV

# Test Kubernetes policies
conftest test manifest/deployment.yaml -p policies/kubernetes.rego

# Test Dockerfile policies
conftest test Dockerfile -p policies/dockerfile.rego
```

2. **Run Security Scans Locally**
```bash
# Install Trivy
brew install aquasecurity/trivy/trivy  # macOS

# Scan image
trivy image $AWS_ACCOUNT_ID.dkr.ecr.us-west-2.amazonaws.com/weatherapp:v1.5.2

# Generate SBOM
syft $AWS_ACCOUNT_ID.dkr.ecr.us-west-2.amazonaws.com/weatherapp:v1.5.2 -o json
```

### Step 9: Configure Monitoring

1. **Access Prometheus**
```bash
# Port forward
kubectl port-forward -n monitoring svc/prometheus-server 9090:80

# Open browser: http://localhost:9090
```

2. **Install Grafana (Optional)**
```bash
helm install grafana grafana/grafana \
  --namespace monitoring \
  --set adminPassword=admin123

# Get password
kubectl get secret --namespace monitoring grafana -o jsonpath="{.data.admin-password}" | base64 -d

# Port forward
kubectl port-forward -n monitoring svc/grafana 3000:80

# Open browser: http://localhost:3000
```

### Step 10: Test Rollback Procedures

1. **GitOps Rollback**
```bash
# Make a change and commit
git add gitops/overlays/dev/deployment-patch.yaml
git commit -m "Test change"
git push

# Wait for Argo CD to sync
argocd app get weatherapp-dev

# Rollback
git revert HEAD
git push

# Argo CD will auto-sync and revert
```

2. **Blue/Green Rollback**
```bash
# Current version
kubectl get svc weatherapp-active -n weatherapp-prod -o jsonpath='{.spec.selector.version}'

# Rollback
kubectl patch svc weatherapp-active -n weatherapp-prod \
  -p '{"spec":{"selector":{"version":"blue"}}}'
```

## Validation Checklist

- [ ] EKS cluster is running
- [ ] Argo CD is installed and accessible
- [ ] Flagger is installed
- [ ] Prometheus is collecting metrics
- [ ] OPA Gatekeeper is enforcing policies
- [ ] GitHub Actions workflows are configured
- [ ] All secrets are set in GitHub
- [ ] Application deploys to dev automatically
- [ ] Staging deployment works
- [ ] Production requires manual approval
- [ ] Canary deployments work correctly
- [ ] Blue/Green switching works
- [ ] Security scans are running
- [ ] Policy validation is working
- [ ] Rollbacks are tested
- [ ] Monitoring is functional

## Troubleshooting

### Issue: Argo CD Not Syncing

```bash
# Check application status
argocd app get weatherapp-dev

# Check logs
kubectl logs -n argocd -l app.kubernetes.io/name=argocd-application-controller

# Force refresh
argocd app sync weatherapp-dev --force
```

### Issue: Flagger Canary Fails

```bash
# Check canary status
kubectl describe canary weatherapp -n weatherapp-dev

# Check Flagger logs
kubectl logs -n flagger-system deployment/flagger

# Check metrics
kubectl logs -n flagger-system deployment/flagger | grep metrics
```

### Issue: Policy Violation

```bash
# Check Gatekeeper logs
kubectl logs -n gatekeeper-system -l control-plane=controller-manager

# List all constraints
kubectl get constraints

# Check specific constraint
kubectl describe k8srequiredlabels
```

### Issue: Image Pull Errors

```bash
# Verify ECR authentication
aws ecr get-login-password --region us-west-2

# Check image exists
aws ecr describe-images --repository-name weatherapp --region us-west-2

# Verify service account has ECR access
kubectl describe serviceaccount weatherapp -n weatherapp-dev
```

## Performance Tuning

### Argo CD
```bash
# Increase sync timeout
kubectl patch configmap argocd-cm -n argocd \
  -p '{"data":{"timeout.reconciliation":"180s"}}'
```

### Flagger
```bash
# Adjust canary intervals
# Edit canary.yaml and change interval/stepWeight
```

### Resource Limits
```bash
# Monitor resource usage
kubectl top pods -n weatherapp-dev

# Adjust limits in deployment-patch.yaml
```

## Security Hardening

1. **Enable Pod Security Standards**
```bash
kubectl label namespace weatherapp-dev \
  pod-security.kubernetes.io/enforce=restricted
```

2. **Network Policies**
```bash
kubectl apply -f - <<EOF
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: weatherapp-netpol
  namespace: weatherapp-dev
spec:
  podSelector:
    matchLabels:
      app: weatherapp
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          name: weatherapp-dev
    ports:
    - protocol: TCP
      port: 8081
  egress:
  - to:
    - namespaceSelector: {}
    ports:
    - protocol: TCP
      port: 53
    - protocol: UDP
      port: 53
EOF
```

3. **Enable Audit Logging**
```bash
# Configure EKS audit logs
aws eks update-cluster-config \
  --name betech-cluster \
  --region us-west-2 \
  --logging '{"clusterLogging":[{"types":["api","audit","authenticator"],"enabled":true}]}'
```

## Next Steps

1. Set up DORA metrics dashboard
2. Implement chaos engineering tests
3. Add service mesh (Istio/Linkerd)
4. Configure advanced observability (Datadog/New Relic)
5. Implement feature flags
6. Add cost monitoring and optimization
7. Set up disaster recovery procedures
8. Implement multi-cluster deployments

## Support and Resources

- Argo CD: https://argo-cd.readthedocs.io/
- Flagger: https://docs.flagger.app/
- OPA Gatekeeper: https://open-policy-agent.github.io/gatekeeper/
- Trivy: https://aquasecurity.github.io/trivy/
- Conftest: https://www.conftest.dev/

## Maintenance

### Weekly Tasks
- Review security scan results
- Update dependencies
- Check for new CVEs
- Review policy violations

### Monthly Tasks
- Update Kubernetes version
- Update Argo CD
- Update Flagger
- Review and update policies
- Cost optimization review

### Quarterly Tasks
- Disaster recovery drills
- Security audit
- Performance review
- Architecture review
