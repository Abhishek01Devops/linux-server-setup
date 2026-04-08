#!/bin/bash
<<<<<<< HEAD
# =============================================================================
# setup.sh — Automated Ubuntu Server Provisioning Script
# Author   : Abhishek (Abhishek01Devops)
# Target   : Ubuntu 22.04/24.04 ARM64 (UTM on Mac)
# Usage    : sudo bash setup.sh
# Log file : /var/log/setup.log
# =============================================================================

set -euo pipefail

DEVOPS_USER="devops"
SSH_PORT="2222"
SSH_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG9BENzuiGbYFgO5iVAvfJBFOlrtw+CqXoiMNjJNTomP abhishekm@Abhisheks-MacBook-Air.local"
NGINX_SITE="myserver"
LOG_FILE="/var/log/setup.log"

GREEN="\033[0;32m"
YELLOW="\033[1;33m"
RED="\033[0;31m"
RESET="\033[0m"

log()     { echo -e "${GREEN}[✔] $1${RESET}" | tee -a "$LOG_FILE"; }
warn()    { echo -e "${YELLOW}[!] $1${RESET}" | tee -a "$LOG_FILE"; }
error()   { echo -e "${RED}[✘] $1${RESET}" | tee -a "$LOG_FILE"; exit 1; }
section() { echo -e "\n${YELLOW}━━━ $1 ━━━${RESET}" | tee -a "$LOG_FILE"; }

if [[ $EUID -ne 0 ]]; then
  error "Run this script as root: sudo bash setup.sh"
fi

mkdir -p "$(dirname "$LOG_FILE")"
echo "========================================" >> "$LOG_FILE"
echo " Setup started: $(date)"                  >> "$LOG_FILE"
echo "========================================" >> "$LOG_FILE"

section "1. System Update"
apt-get update -y >> "$LOG_FILE" 2>&1
apt-get upgrade -y >> "$LOG_FILE" 2>&1
log "System updated"

section "2. Installing Packages"
PACKAGES=(nginx git curl ufw fail2ban)
for pkg in "${PACKAGES[@]}"; do
  if dpkg -l | grep -q "^ii  $pkg"; then
    warn "$pkg already installed — skipping"
  else
    apt-get install -y "$pkg" >> "$LOG_FILE" 2>&1
    log "$pkg installed"
  fi
done

section "3. User Setup"
if id "$DEVOPS_USER" &>/dev/null; then
  warn "User '$DEVOPS_USER' already exists — skipping"
else
  useradd -m -s /bin/bash "$DEVOPS_USER"
  usermod -aG sudo "$DEVOPS_USER"
  log "User '$DEVOPS_USER' created and added to sudo group"
fi

SSH_DIR="/home/$DEVOPS_USER/.ssh"
mkdir -p "$SSH_DIR"
chmod 700 "$SSH_DIR"

if [[ "$SSH_KEY" == *"your-public-key-here"* ]]; then
  warn "SSH key not set — skipping authorized_keys (add it manually)"
else
  echo "$SSH_KEY" >> "$SSH_DIR/authorized_keys"
  chmod 600 "$SSH_DIR/authorized_keys"
  chown -R "$DEVOPS_USER:$DEVOPS_USER" "$SSH_DIR"
  log "SSH key added for '$DEVOPS_USER'"
fi

section "4. SSH Hardening"
SSHD_CONFIG="/etc/ssh/sshd_config"
cp "$SSHD_CONFIG" "${SSHD_CONFIG}.bak.$(date +%Y%m%d)"
log "sshd_config backed up"

declare -A SSH_SETTINGS=(
  ["Port"]="$SSH_PORT"
  ["PermitRootLogin"]="no"
  ["PasswordAuthentication"]="no"
  ["PubkeyAuthentication"]="yes"
  ["AuthorizedKeysFile"]=".ssh/authorized_keys"
  ["X11Forwarding"]="no"
  ["MaxAuthTries"]="3"
  ["LoginGraceTime"]="20"
  ["AllowUsers"]="$DEVOPS_USER"
)

for key in "${!SSH_SETTINGS[@]}"; do
  val="${SSH_SETTINGS[$key]}"
  if grep -qE "^#?${key}" "$SSHD_CONFIG"; then
    sed -i "s|^#\?${key}.*|${key} ${val}|" "$SSHD_CONFIG"
  else
    echo "${key} ${val}" >> "$SSHD_CONFIG"
  fi
  log "SSH: $key set to $val"
done

systemctl restart ssh >> "$LOG_FILE" 2>&1
log "SSH service restarted"

section "5. Firewall (UFW)"
ufw --force reset >> "$LOG_FILE" 2>&1
ufw default deny incoming >> "$LOG_FILE" 2>&1
ufw default allow outgoing >> "$LOG_FILE" 2>&1
ufw allow "$SSH_PORT/tcp" comment 'SSH custom port' >> "$LOG_FILE" 2>&1
ufw allow 'Nginx Full' >> "$LOG_FILE" 2>&1
ufw --force enable >> "$LOG_FILE" 2>&1
log "UFW enabled with rules: SSH ($SSH_PORT), Nginx Full"

section "6. Nginx Configuration"
WEB_ROOT="/var/www/$NGINX_SITE"
mkdir -p "$WEB_ROOT"

cat > "$WEB_ROOT/index.html" <<EOF
<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8"><title>$NGINX_SITE</title></head>
<body>
  <h1>Server provisioned by setup.sh</h1>
  <p>Deployed on: $(date)</p>
  <p>User: $DEVOPS_USER | SSH Port: $SSH_PORT</p>
</body>
</html>
EOF

cat > "/etc/nginx/sites-available/$NGINX_SITE" <<EOF
server {
    listen 80;
    server_name _;

    root $WEB_ROOT;
    index index.html;

    access_log /var/log/nginx/${NGINX_SITE}_access.log;
    error_log  /var/log/nginx/${NGINX_SITE}_error.log;

    location / {
        try_files \$uri \$uri/ =404;
    }
}
EOF

ln -sf "/etc/nginx/sites-available/$NGINX_SITE" \
       "/etc/nginx/sites-enabled/$NGINX_SITE"
rm -f /etc/nginx/sites-enabled/default
nginx -t >> "$LOG_FILE" 2>&1
log "Nginx config valid"
systemctl restart nginx >> "$LOG_FILE" 2>&1
log "Nginx restarted with site '$NGINX_SITE'"

section "7. Enable Services on Boot"
for svc in nginx ssh; do
  systemctl enable "$svc" >> "$LOG_FILE" 2>&1
  log "$svc enabled on boot"
done

section "8. Log Rotation via Cron"
CRON_JOB="0 2 * * * root find /var/log/nginx -name '*.log' -mtime +7 -exec gzip {} \;"
CRON_FILE="/etc/cron.d/nginx-log-rotation"
echo "$CRON_JOB" > "$CRON_FILE"
chmod 644 "$CRON_FILE"
log "Cron job added: compress Nginx logs older than 7 days"

section "9. Health Check"
echo "" | tee -a "$LOG_FILE"
echo "── Disk Usage ──────────────────────────" | tee -a "$LOG_FILE"
df -h | tee -a "$LOG_FILE"
echo "── Memory ──────────────────────────────" | tee -a "$LOG_FILE"
free -h | tee -a "$LOG_FILE"
echo "── Uptime ──────────────────────────────" | tee -a "$LOG_FILE"
uptime | tee -a "$LOG_FILE"
echo "── Services ────────────────────────────" | tee -a "$LOG_FILE"
for svc in nginx ssh ufw; do
  STATUS=$(systemctl is-active "$svc" 2>/dev/null || echo "inactive")
  if [[ "$STATUS" == "active" ]]; then
    log "$svc is running"
  else
    warn "$svc is NOT running"
  fi
done
echo "── Firewall Rules ──────────────────────" | tee -a "$LOG_FILE"
ufw status verbose | tee -a "$LOG_FILE"
echo "── Listening Ports ─────────────────────" | tee -a "$LOG_FILE"
ss -tlnp | tee -a "$LOG_FILE"

echo ""
echo -e "${GREEN}╔══════════════════════════════════════════╗${RESET}"
echo -e "${GREEN}║   ✅  Server setup complete!             ║${RESET}"
echo -e "${GREEN}║                                          ║${RESET}"
echo -e "${GREEN}║   SSH  : ssh $DEVOPS_USER@<ip> -p $SSH_PORT        ║${RESET}"
echo -e "${GREEN}║   Web  : http://<ip>                     ║${RESET}"
echo -e "${GREEN}║   Log  : $LOG_FILE            ║${RESET}"
echo -e "${GREEN}╚══════════════════════════════════════════╝${RESET}"

echo "Setup completed: $(date)" >> "$LOG_FILE"
=======

echo "Updating system packages..."
sudo apt update -y
sudo apt upgrade -y

echo "Installing required tools..."
sudo apt install -y git curl nginx ufw

echo "Checking installed versions..."
git --version
nginx -v

echo "Starting Nginx service..."
sudo systemctl start nginx
sudo systemctl enable nginx

echo "Configuring firewall..."
sudo ufw allow 80/tcp
sudo ufw allow 2222/tcp
sudo ufw enable

echo "Firewall status:"
sudo ufw status

echo "Testing web server..."
curl localhost

echo "System setup completed successfully."
>>>>>>> 4a6bd995355c0c97a3b288b3ff2d3ddd6be37d7a
