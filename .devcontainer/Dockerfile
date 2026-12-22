FROM mcr.microsoft.com/devcontainers/base:ubuntu

# Install essential tools + Node.js (needed for Open Code CLI)
# + python3 & sudo (needed by openhop setup-codespaces.sh)
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        curl \
        git \
        ca-certificates \
        python3 \
        sudo \
    && rm -rf /var/lib/apt/lists/*

# openhop expects a non-root user with passwordless sudo (like Codespaces 'vscode' user)
RUN groupadd -g 1000 vscode \
    && useradd -u 1000 -g vscode -m -s /bin/bash vscode \
    && echo "vscode ALL=(root) NOPASSWD:ALL" > /etc/sudoers.d/vscode \
    && chmod 0440 /etc/sudoers.d/vscode

# Install Node.js (Open Code CLI is distributed via npm)
RUN curl -fsSL https://deb.nodesource.com/setup_20.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

# Install Open Code CLI globally
RUN npm install -g @opencode/ai

WORKDIR /workspaces/STNX

# Make workspace writable by the vscode user
RUN chown -R vscode:vscode /workspaces/STNX 2>/dev/null || true

USER vscode
