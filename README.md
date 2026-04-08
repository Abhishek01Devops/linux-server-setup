# 🚀 Auto Server Setup Script

Automated Ubuntu server provisioning script — built as part of my DevOps learning journey (Days 1–30).

Run one script on a fresh Ubuntu server and get a fully hardened, production-ready setup in under 2 minutes.

## What It Does
| Step | What happens |
|---|---|
| 1. System update | apt update && apt upgrade |
| 2. Package install | Nginx, Git, Curl, UFW, Fail2ban |
| 3. User setup | Creates devops user, adds SSH key |
| 4. SSH hardening | Custom port, disable root/password login |
| 5. UFW firewall | Default deny, allow SSH + Nginx only |
| 6. Nginx setup | Server block, web root, access/error logs |
| 7. Boot services | Enables Nginx + SSH on boot |
| 8. Log rotation | Cron job compresses Nginx logs older than 7 days |
| 9. Health check | Disk, memory, uptime, services, ports |

## Usage
```bash
git clone https://github.com/Abhishek01Devops/linux-server-setup.git
cd linux-server-setup
nano setup.sh  # add your SSH key
sudo bash setup.sh
```

## Skills Used
- Bash scripting, functions, loops
- SSH hardening
- UFW firewall
- Nginx server blocks
- Cron jobs & log rotation
- systemctl service management
- Linux users & permissions

## Environment
- OS: Ubuntu 24.04 ARM64
- Tested on: UTM VM on MacBook Air
