#!/bin/bash
# Setup script for Modern DevOps/DevSecOps Pipeline

set -e

echo "=========================================="
echo "Modern DevOps/DevSecOps Pipeline Setup"
echo "=========================================="
echo ""

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check prerequisites
echo "Checking prerequisites..."
echo ""

MISSING_TOOLS=()

if ! command_exists aws; then
    MISSING_TOOLS+=("aws-cli")
fi

if ! command_exists kubectl; then
    MISSING_TOOLS+=("kubectl")
fi

if ! command_exists terraform; then
    MISSING_TOOLS+=("terraform")
fi

if ! command_exists helm; then
    MISSING_TOOLS+=("helm")
fi

if ! command_exists docker; then
    MISSING_TOOLS+=("docker")
fi

if ! command_exists git; then
    MISSING_TOOLS+=("git")
fi

if [ ${#MISSING_TOOLS[@]} -ne 0 ]; then
    echo "❌ Missing required tools:"
    printf '%s\n' "${MISSING_TOOLS[@]}"
    echo ""
    echo "Please install the missing tools and try again."
    exit 1
fi

echo "✅ All required tools are installed"
echo ""

# Install optional tools
echo "Installing optional security tools..."
echo ""

# Install Conftest if not present
if ! command_exists conftest; then
    echo "Installing Conftest..."
    if [[ "$OSTYPE" == "darwin"* ]]; then
        brew install conftest
    else
        wget https://github.com/open-policy-agent/conftest/releases/download/v0.49.1/conftest_0.49.1_Linux_x86_64.tar.gz
        tar xzf conftest_0.49.1_Linux_x86_64.tar.gz
        sudo mv conftest /usr/local/bin/
        rm conftest_0.49.1_Linux_x86_64.tar.gz
    fi
    echo "✅ Conftest installed"
else
    echo "✅ Conftest already installed"
fi

# Install Trivy if not present
if ! command_exists trivy; then
    echo "Installing Trivy..."
    if [[ "$OSTYPE" == "darwin"* ]]; then
        brew install aquasecurity/trivy/trivy
    else
        wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | sudo apt-key add -
        echo "deb https://aquasecurity.github.io/trivy-repo/deb $(lsb_release -sc) main" | sudo tee -a /etc/apt/sources.list.d/trivy.list
        sudo apt-get update
        sudo apt-get install trivy
    fi
    echo "✅ Trivy installed"
else
    echo "✅ Trivy already installed"
fi

# Install Syft if not present
if ! command_exists syft; then
    echo "Installing Syft..."
    curl -sSfL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sh -s -- -b /usr/local/bin
    echo "✅ Syft installed"
else
    echo "✅ Syft already installed"
fi

# Install OPA if not present
if ! command_exists opa; then
    echo "Installing OPA..."
    curl -L -o opa https://openpolicyagent.org/downloads/latest/opa_$(uname -s | tr '[:upper:]' '[:lower:]')_amd64
    chmod +x opa
    sudo mv opa /usr/local/bin/
    echo "✅ OPA installed"
else
    echo "✅ OPA already installed"
fi

# Install argocd CLI if not present
if ! command_exists argocd; then
    echo "Installing Argo CD CLI..."
    if [[ "$OSTYPE" == "darwin"* ]]; then
        brew install argocd
    else
        curl -sSL -o argocd https://github.com/argoproj/argo-cd/releases/latest/download/argocd-linux-amd64
        chmod +x argocd
        sudo mv argocd /usr/local/bin/
    fi
    echo "✅ Argo CD CLI installed"
else
    echo "✅ Argo CD CLI already installed"
fi

echo ""
echo "=========================================="
echo "Setup Complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. Review MODERN_DEVOPS_ARCHITECTURE.md for architecture overview"
echo "2. Follow IMPLEMENTATION_GUIDE.md for step-by-step setup"
echo "3. Configure AWS credentials: aws configure"
echo "4. Set up GitHub secrets for CI/CD"
echo "5. Deploy infrastructure: cd eks-terraform-deploy-INADEV && terraform init"
echo ""
echo "Tools installed:"
echo "  ✅ AWS CLI"
echo "  ✅ kubectl"
echo "  ✅ Terraform"
echo "  ✅ Helm"
echo "  ✅ Docker"
echo "  ✅ Git"
echo "  ✅ Conftest"
echo "  ✅ Trivy"
echo "  ✅ Syft"
echo "  ✅ OPA"
echo "  ✅ Argo CD CLI"
echo ""
